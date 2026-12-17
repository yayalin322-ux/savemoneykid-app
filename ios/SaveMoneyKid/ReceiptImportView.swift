import SwiftUI
import AVFoundation
import VisionKit
import Vision
import PhotosUI

@MainActor
struct ReceiptImportView: View {
    @EnvironmentObject private var store: LocalStore
    @Environment(\.dismiss) private var dismiss
    @State private var left: String?
    @State private var right: String?
    @State private var scanning: ScanSide?
    @State private var photo: PhotosPickerItem?
    @State private var photoWork: UUID?
    @State private var cameraPending = false
    @State private var receipt: ReceiptQR?
    @State private var draft: [ExpenseCategory?] = []
    @State private var totalCategory: ExpenseCategory?
    @State private var byItems = false
    @State private var message: String?
    @State private var savedCount: Int?

    private enum ScanSide: String, Identifiable { case left, right; var id: String { rawValue } }

    var body: some View {
        Form {
            Section("取得發票") {
                Text("請用同一張紙本發票上的 QR Code，先掃左碼，再掃右碼。手機載具條碼不能用在這裡。")
                Button(left == nil ? "掃左邊 QR Code" : "重新掃左邊 QR Code", systemImage: "qrcode.viewfinder") { openCamera(.left) }
                Button(right == nil ? "掃右邊 QR Code" : "重新掃右邊 QR Code", systemImage: "qrcode.viewfinder") { openCamera(.right) }
                    .disabled(left == nil)
                PhotosPicker(selection: $photo, matching: .images) {
                    Label("從相簿選一張發票", systemImage: "photo")
                }
                if photoWork != nil { ProgressView("正在讀取照片中的 QR Code…") }
                if let message, receipt == nil { Text(message).foregroundStyle(.red) }
            }
            .disabled(photoWork != nil || cameraPending || savedCount != nil)

            if let receipt {
                Section("發票資訊") {
                    LabeledContent("發票號碼", value: receipt.number)
                    LabeledContent("日期", value: receipt.date.formatted(date: .abbreviated, time: .omitted))
                    LabeledContent("發票總額", value: "NT$\(receipt.total.formatted())")
                    if !receipt.itemsAreComplete {
                        Text("讀到 \(receipt.items.count) / \(receipt.transactionCount) 項。品項不完整或加總和總額不同，先補掃同張右碼；仍不符時只能選整張總額。")
                            .foregroundStyle(.secondary)
                    }
                }
                Section("確認分類") {
                    if receipt.itemsAreComplete {
                        Picker("入帳方式", selection: $byItems) {
                            Text("逐項分類").tag(true)
                            Text("只記整張總額").tag(false)
                        }
                        .pickerStyle(.segmented)
                    }
                    if byItems && receipt.itemsAreComplete {
                        ForEach(Array(receipt.items.enumerated()), id: \.offset) { index, item in
                            if draft.indices.contains(index) {
                                VStack(alignment: .leading, spacing: 5) {
                                    Text("\(item.name) · NT$\(item.amount.formatted())")
                                    categoryPicker("分類", selection: Binding(
                                        get: { draft.indices.contains(index) ? draft[index] : nil },
                                        set: { if draft.indices.contains(index) { draft[index] = $0 } }
                                    ))
                                }
                            }
                        }
                    } else {
                        categoryPicker("整張分類", selection: $totalCategory)
                    }
                    if let message { Text(message).foregroundStyle(.red) }
                    Text("請先確認分類。整張與逐項只能擇一，入帳金額不會多算。")
                        .font(.footnote).foregroundStyle(.secondary)
                    Button("確認入帳 NT$\(receipt.total.formatted())") { post(receipt) }
                        .disabled(!ready(receipt) || photoWork != nil || savedCount != nil)
                }
            }
            if let savedCount {
                Section {
                    Label("已入帳 \(savedCount) 筆", systemImage: "checkmark.circle.fill")
                    Button("回記帳") { dismiss() }
                    Button("掃另一張") { reset() }
                }
            }
        }
        .navigationTitle("掃描紙本發票")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $scanning) { side in
            VStack(spacing: 10) {
                HStack {
                    Text(side == .left ? "點一下發票左邊的 QR Code" : "點一下同一張發票右邊的 QR Code").font(.headline)
                    Spacer()
                    Button("取消") { scanning = nil }
                }
                .padding(.horizontal)
                ReceiptCamera { result in
                    scanning = nil
                    switch result {
                    case .success(let raw): capture(raw, side: side)
                    case .failure: message = "暫時無法使用相機，可以從相簿選發票。"
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 14))
                .padding(.horizontal)
                Text("只在這支手機讀取，不會上傳發票。").font(.footnote)
            }
            .padding(.vertical)
        }
        .onChange(of: photo) { _, item in
            guard let item else { return }
            let id = UUID()
            photoWork = id
            Task {
                defer { if photoWork == id { photoWork = nil; photo = nil } }
                do {
                    guard let data = try await item.loadTransferable(type: Data.self), data.count <= 30_000_000 else {
                        if photoWork == id { message = "讀不到這張照片，或照片檔案太大。" }
                        return
                    }
                    let payloads = try await Task.detached(priority: .userInitiated) {
                        let request = VNDetectBarcodesRequest()
                        request.symbologies = [.qr]
                        try VNImageRequestHandler(data: data).perform([request])
                        return (request.results ?? []).compactMap(\.payloadStringValue)
                    }.value
                    guard photoWork == id else { return }
                    photoCaptured(payloads)
                } catch {
                    if photoWork == id { message = "讀不到照片的 QR Code，請重拍或使用相機掃描。" }
                }
            }
        }
        .onDisappear { photoWork = nil }
    }

    private func categoryPicker(_ label: String, selection: Binding<ExpenseCategory?>) -> some View {
        Picker(label, selection: selection) {
            Text("待確認").tag(nil as ExpenseCategory?)
            ForEach(ExpenseCategory.allCases) { Text($0.rawValue).tag(Optional($0)) }
        }
    }

    private func openCamera(_ side: ScanSide) {
        guard DataScannerViewController.isSupported else {
            message = "這支裝置不支援即時掃描，可以從相簿選發票。"
            return
        }
        cameraPending = true
        Task {
            defer { cameraPending = false }
            let status = AVCaptureDevice.authorizationStatus(for: .video)
            let allowed: Bool
            switch status {
            case .authorized: allowed = true
            case .notDetermined: allowed = await AVCaptureDevice.requestAccess(for: .video)
            default: allowed = false
            }
            guard allowed else {
                message = "未開放相機權限，可以從相簿選發票，或到設定開啟相機。"
                return
            }
            guard DataScannerViewController.isAvailable else {
                message = "相機目前無法掃描，可以從相簿選發票。"
                return
            }
            message = nil
            scanning = side
        }
    }

    private func capture(_ raw: String, side: ScanSide) {
        switch side {
        case .left:
            guard let parsed = try? ReceiptQR.parse(left: raw) else {
                message = "這不是支援的發票左碼。請掃國內紙本電子發票的左 QR Code。"
                return
            }
            left = raw
            right = nil
            show(parsed)
        case .right:
            guard let left, ReceiptQR.isRight(raw), let parsed = try? ReceiptQR.parse(left: left, right: raw) else {
                message = "讀不到右碼。請掃同一張紙本發票的右 QR Code。"
                return
            }
            right = raw
            show(parsed)
        }
    }

    private func photoCaptured(_ codes: [String]) {
        let unique = Set(codes)
        let candidates = unique.filter { (try? ReceiptQR.parse(left: $0)) != nil }
        let continuations = unique.filter { ReceiptQR.isRight($0) }
        guard candidates.count == 1, continuations.count <= 1, let primary = candidates.first,
              let parsed = try? ReceiptQR.parse(left: primary, right: continuations.first) else {
            message = "請選只有一張國內紙本電子發票的照片，並讓左、右兩個 QR Code 清楚可見。"
            return
        }
        left = primary
        right = continuations.first
        show(parsed)
    }

    private func show(_ parsed: ReceiptQR) {
        receipt = parsed
        draft = parsed.items.map { item in
            switch ReceiptCategoryRule.suggest(item.name) {
            case .drinks: return .drinks
            case .snack: return .snack
            case .food: return .food
            case .supplies: return .supplies
            case .transit: return .transit
            case nil: return nil
            }
        }
        totalCategory = nil
        byItems = parsed.itemsAreComplete
        message = nil
    }

    private func ready(_ parsed: ReceiptQR) -> Bool {
        if byItems {
            return ReceiptPosting.amounts(for: parsed, byItems: true) != nil
                && draft.count == parsed.items.count && draft.allSatisfy { $0 != nil }
        }
        return totalCategory != nil
    }

    private func post(_ parsed: ReceiptQR) {
        guard ready(parsed), savedCount == nil else { return }
        let entries: [Expense]
        if byItems {
            entries = zip(parsed.items, draft).compactMap { row, category in
                guard let category else { return nil }
                return Expense(amount: row.amount, category: category, note: String(row.name.prefix(120)),
                               date: parsed.date, paperReceiptKey: parsed.ledgerKey)
            }
        } else {
            guard let totalCategory else { return }
            entries = [Expense(amount: parsed.total, category: totalCategory, note: "紙本發票 \(parsed.number)",
                               date: parsed.date, paperReceiptKey: parsed.ledgerKey)]
        }
        switch store.savePaperReceipt(key: parsed.ledgerKey, total: parsed.total, entries: entries) {
        case .saved:
            reset()
            savedCount = entries.count
        case .duplicate: message = "這張發票已入帳，沒有再記一次。"
        case .invalid: message = "金額或分類有變動，沒有入帳。請重新核對。"
        case .unavailable: message = "未能儲存，不會加入任何品項。請稍後再試。"
        }
    }

    private func reset() {
        left = nil; right = nil; receipt = nil; draft = []; totalCategory = nil
        byItems = false; message = nil; savedCount = nil
    }
}

@MainActor
private struct ReceiptCamera: UIViewControllerRepresentable {
    let finish: (Result<String, Error>) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(finish: finish) }

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let scanner = DataScannerViewController(recognizedDataTypes: [.barcode(symbologies: [.qr])],
            qualityLevel: .balanced, recognizesMultipleItems: true, isHighFrameRateTrackingEnabled: false,
            isPinchToZoomEnabled: true, isGuidanceEnabled: true, isHighlightingEnabled: true)
        scanner.delegate = context.coordinator
        Task { @MainActor [weak scanner] in
            guard let scanner, scanner.delegate != nil else { return }
            do { try scanner.startScanning() }
            catch { context.coordinator.finishOnce(.failure(error)) }
        }
        return scanner
    }

    func updateUIViewController(_ scanner: DataScannerViewController, context: Context) {}

    static func dismantleUIViewController(_ scanner: DataScannerViewController, coordinator: Coordinator) {
        scanner.stopScanning()
        scanner.delegate = nil
    }

    @MainActor final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        let finish: (Result<String, Error>) -> Void
        private var completed = false
        init(finish: @escaping (Result<String, Error>) -> Void) { self.finish = finish }

        func dataScanner(_ dataScanner: DataScannerViewController, didTapOn item: RecognizedItem) {
            if case .barcode(let barcode) = item, let raw = barcode.payloadStringValue {
                dataScanner.stopScanning()
                finishOnce(.success(raw))
            }
        }

        func dataScanner(_ dataScanner: DataScannerViewController, becameUnavailableWithError error: DataScannerViewController.ScanningUnavailable) {
            finishOnce(.failure(error))
        }

        func finishOnce(_ result: Result<String, Error>) {
            guard !completed else { return }
            completed = true
            finish(result)
        }
    }
}
