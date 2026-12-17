import SwiftUI
import AVFoundation
import CoreMedia
import Vision
import PhotosUI
import ImageIO

@MainActor
struct ReceiptImportView: View {
    @EnvironmentObject private var store: LocalStore
    @Environment(\.dismiss) private var dismiss
    private struct ScanSession: Identifiable { let id = UUID() }
    @State private var scanning: ScanSession?
    @State private var photo: PhotosPickerItem?
    @State private var photoWork: UUID?
    @State private var cameraPending = false
    @State private var receipt: ReceiptQR?
    @State private var draft: [ExpenseCategory?] = []
    @State private var totalCategory: ExpenseCategory?
    @State private var byItems = false
    @State private var message: String?
    @State private var savedCount: Int?

    var body: some View {
        Form {
            Section("取得發票") {
                Text("把同一張發票的左右兩個 QR Code 一起對準鏡頭。讀到兩個才會進入確認畫面。")
                Button(receipt == nil ? "一次掃兩個 QR Code" : "重新掃描發票", systemImage: "qrcode.viewfinder") { openCamera() }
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
                        Text("讀到 \(receipt.items.count) / \(receipt.transactionCount) 項。品項不完整或加總和總額不同，兩碼都已讀取，但只能選整張總額。")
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
        .sheet(item: $scanning) { token in
            VStack(spacing: 10) {
                HStack {
                    Text("讓左右兩個 QR Code 同時入鏡").font(.headline)
                    Spacer()
                    Button("取消") { scanning = nil }
                }
                .padding(.horizontal)
                ReceiptCamera { result in
                    guard scanning?.id == token.id else { return }
                    scanning = nil
                    switch result {
                    case .success(let parsed): show(parsed)
                    case .failure: message = "暫時無法使用相機，可以從相簿選發票。"
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 14))
                .padding(.horizontal)
                Text("請平放一張發票。兩個 QR Code 都讀到就會自動完成。")
                    .font(.footnote).multilineTextAlignment(.center)
                    .padding(.horizontal)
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
                    let parsed = try await Task.detached(priority: .userInitiated) {
                        try ReceiptFrameDecoder.decode(photo: data)
                    }.value
                    guard photoWork == id else { return }
                    show(parsed)
                } catch {
                    if photoWork == id { message = "請選只有一張發票、左右兩個 QR 都清楚可見的照片。" }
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

    private func openCamera() {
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
            guard AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back) != nil else {
                message = "相機目前無法掃描，可以從相簿選發票。"
                return
            }
            message = nil
            scanning = ScanSession()
        }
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
        receipt = nil; draft = []; totalCategory = nil
        byItems = false; message = nil; savedCount = nil
    }
}

private enum ReceiptFrameDecoder {
    static func decode(photo data: Data) throws -> ReceiptQR {
        let source = CGImageSourceCreateWithData(data as CFData, nil)
        let properties = source.flatMap { CGImageSourceCopyPropertiesAtIndex($0, 0, nil) as? [String: Any] }
        let orientation = (properties?[kCGImagePropertyOrientation as String] as? UInt32)
            .flatMap(CGImagePropertyOrientation.init(rawValue:)) ?? .up
        return try decode(VNImageRequestHandler(data: data, orientation: orientation))
    }

    static func decode(frame: CMSampleBuffer, orientation: CGImagePropertyOrientation) throws -> ReceiptQR {
        try decode(VNImageRequestHandler(cmSampleBuffer: frame, orientation: orientation))
    }

    private static func decode(_ handler: VNImageRequestHandler) throws -> ReceiptQR {
        let request = VNDetectBarcodesRequest()
        request.symbologies = [.qr]
        try handler.perform([request])
        let observations = (request.results ?? []).compactMap { observation in
            observation.payloadStringValue.map { ReceiptQR.FrameCode(payload: $0, bounds: observation.boundingBox) }
        }
        return try ReceiptQR.parseCapture(observations)
    }
}

@MainActor
private struct ReceiptCamera: UIViewControllerRepresentable {
    let finish: (Result<ReceiptQR, Error>) -> Void

    func makeUIViewController(context: Context) -> ReceiptCameraController {
        ReceiptCameraController(finish: finish)
    }

    func updateUIViewController(_ controller: ReceiptCameraController, context: Context) {}

    static func dismantleUIViewController(_ controller: ReceiptCameraController, coordinator: ()) {
        controller.camera.stop()
    }
}

@MainActor
private final class ReceiptCameraController: UIViewController {
    let camera: ReceiptCameraSession
    private let preview: AVCaptureVideoPreviewLayer

    init(finish: @escaping (Result<ReceiptQR, Error>) -> Void) {
        let camera = ReceiptCameraSession(finish: finish)
        self.camera = camera
        self.preview = AVCaptureVideoPreviewLayer(session: camera.session)
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("Storyboard initialization is unsupported") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        preview.videoGravity = .resizeAspectFill
        view.layer.addSublayer(preview)
        camera.start()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        preview.frame = view.bounds
        if let connection = preview.connection, connection.isVideoRotationAngleSupported(90) {
            connection.videoRotationAngle = 90
        }
    }
}

/// The same serial queue owns session configuration and frames. A failed frame is discarded in full.
private final class ReceiptCameraSession: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate {
    enum CameraError: Error { case unavailable }
    let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "tw.savemoneykid.receipt-camera")
    private let finish: (Result<ReceiptQR, Error>) -> Void
    private var completed = false
    private var outputOrientation: CGImagePropertyOrientation = .right
    private var lastRead = TimeInterval(0)

    init(finish: @escaping (Result<ReceiptQR, Error>) -> Void) { self.finish = finish }

    func start() {
        queue.async { [self] in
            do { try configure() }
            catch { complete(.failure(error)); return }
            session.startRunning()
            if !session.isRunning { complete(.failure(CameraError.unavailable)) }
        }
    }

    func stop() {
        queue.async { [self] in
            completed = true
            if session.isRunning { session.stopRunning() }
        }
    }

    private func configure() throws {
        guard let rear = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back) else {
            throw CameraError.unavailable
        }
        let input = try AVCaptureDeviceInput(device: rear)
        let output = AVCaptureVideoDataOutput()
        output.alwaysDiscardsLateVideoFrames = true
        session.beginConfiguration()
        defer { session.commitConfiguration() }
        if session.canSetSessionPreset(.high) { session.sessionPreset = .high }
        guard session.canAddInput(input) else { throw CameraError.unavailable }
        session.addInput(input)
        guard session.canAddOutput(output) else { throw CameraError.unavailable }
        session.addOutput(output)
        output.setSampleBufferDelegate(self, queue: queue)
        if let connection = output.connection(with: .video), connection.isVideoRotationAngleSupported(90) {
            connection.videoRotationAngle = 90
            outputOrientation = .up
        }
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        let now = ProcessInfo.processInfo.systemUptime
        guard !completed, now - lastRead >= 0.22 else { return }
        lastRead = now
        guard let parsed = try? ReceiptFrameDecoder.decode(frame: sampleBuffer, orientation: outputOrientation) else { return }
        complete(.success(parsed))
    }

    private func complete(_ result: Result<ReceiptQR, Error>) {
        guard !completed else { return }
        completed = true
        DispatchQueue.main.async { [finish] in finish(result) }
        queue.async { [self] in if session.isRunning { session.stopRunning() } }
    }
}
