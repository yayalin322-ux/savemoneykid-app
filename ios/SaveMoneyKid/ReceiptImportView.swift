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
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if let savedCount {
                    VStack(alignment: .leading, spacing: 12) {
                        Label("已入帳 \(savedCount) 筆", systemImage: "checkmark.circle.fill")
                            .font(SMKFont.heading())
                        Button("掃另一張", action: reset).buttonStyle(HardButtonStyle())
                    }
                    .padding(16).hardCard()
                    Button("回記帳") { dismiss() }.buttonStyle(HardButtonStyle(fill: SMKColor.card))
                } else if let receipt {
                    review(receipt)
                } else {
                    captureControls
                    if photoWork != nil { ProgressView("正在讀取照片中的 QR Code…") }
                    if cameraPending { ProgressView("正在準備相機…") }
                    if let message { notice(message) }
                }
            }
            .foregroundStyle(SMKColor.ink)
            .padding(16).padding(.bottom, 24)
        }
        .background(SMKColor.paper.ignoresSafeArea())
        .tint(SMKColor.coral)
        .navigationTitle("掃描紙本發票")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $scanning) { token in
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("掃描紙本發票").font(SMKFont.title(23))
                        Text("左右兩個 QR Code 一起入鏡")
                            .font(SMKFont.caption(13)).foregroundStyle(SMKColor.inkMuted)
                    }
                    Spacer(minLength: 8)
                    Button { scanning = nil } label: {
                        Image(systemName: "xmark")
                            .font(SMKFont.body(15, weight: .bold))
                            .frame(width: 44, height: 44)
                            .background(SMKColor.peach, in: Circle())
                            .overlay(Circle().strokeBorder(SMKColor.ink, lineWidth: 1.5))
                    }
                    .buttonStyle(.plain).accessibilityLabel("取消掃描")
                }
                ReceiptCamera { result in
                    guard scanning?.id == token.id else { return }
                    scanning = nil
                    switch result {
                    case .success(let parsed): show(parsed)
                    case .failure: message = "暫時無法使用相機，可以從相簿選發票。"
                    }
                }
                .overlay {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(SMKColor.yellow, style: StrokeStyle(lineWidth: 2, dash: [9, 6]))
                        .aspectRatio(2, contentMode: .fit)
                        .padding(24)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .hardCard()
                Label("一次放一張發票。讀到兩個 QR 後會自動進入確認，不會上傳。", systemImage: "lock.shield")
                    .font(SMKFont.caption(13)).foregroundStyle(SMKColor.inkMuted)
            }
            .padding(16).padding(.vertical, 8)
            .foregroundStyle(SMKColor.ink)
            .background(SMKColor.paper.ignoresSafeArea())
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

    private var captureControls: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("紙本發票記帳", systemImage: "qrcode.viewfinder").font(SMKFont.heading())
            Text("把同一張發票的兩個 QR Code 一起對準鏡頭，讀到後再確認分類。")
                .font(SMKFont.body(15)).foregroundStyle(SMKColor.inkMuted)
            Button(action: openCamera) { Label("一次掃兩個 QR Code", systemImage: "camera") }
                .buttonStyle(HardButtonStyle(isEnabled: photoWork == nil && !cameraPending))
            photoPicker
            Label("只在這支手機讀取，不會上傳。", systemImage: "lock.shield")
                .font(SMKFont.caption(13)).foregroundStyle(SMKColor.inkMuted)
        }
        .padding(16).hardCard()
        .disabled(photoWork != nil || cameraPending)
    }

    private var photoPicker: some View {
        PhotosPicker(selection: $photo, matching: .images) {
            Label("從相簿選發票", systemImage: "photo")
        }
        .buttonStyle(HardButtonStyle(fill: SMKColor.peach, isEnabled: photoWork == nil))
        .disabled(photoWork != nil)
    }

    private func review(_ receipt: ReceiptQR) -> some View {
        let canPost = ready(receipt) && photoWork == nil
        return VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 7) {
                Label("發票總額", systemImage: "doc.text").font(SMKFont.heading(16))
                Text("NT$\(receipt.total.formatted())").font(SMKFont.title(30))
                Text("\(receipt.number) · \(receipt.date.formatted(date: .abbreviated, time: .omitted))")
                    .font(SMKFont.caption()).foregroundStyle(SMKColor.inkMuted)
                if !receipt.itemsAreComplete {
                    Text("讀到 \(receipt.items.count) / \(receipt.transactionCount) 項。品項不完整或與總額不符，這張只能記整張總額。")
                        .font(SMKFont.caption(13)).foregroundStyle(SMKColor.coral)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16).hardCard()
            VStack(alignment: .leading, spacing: 12) {
                Text("確認分類").font(SMKFont.heading())
                if receipt.itemsAreComplete {
                    HStack(spacing: 8) {
                        modeButton("逐項分類", itemMode: true)
                        modeButton("只記整張總額", itemMode: false)
                    }
                }
                if byItems && receipt.itemsAreComplete {
                    ForEach(Array(receipt.items.enumerated()), id: \.offset) { index, item in
                        if draft.indices.contains(index) {
                            categoryRow(item.name, detail: "NT$\(item.amount.formatted())", selection: Binding(
                                get: { draft.indices.contains(index) ? draft[index] : nil },
                                set: { if draft.indices.contains(index) { draft[index] = $0 } }
                            ))
                        }
                    }
                } else {
                    categoryRow("整張分類", detail: nil, selection: $totalCategory)
                }
                Text("整張與逐項只能擇一，確認分類後才會入帳。")
                    .font(SMKFont.caption(13)).foregroundStyle(SMKColor.inkMuted)
            }
            if let message { notice(message) }
            if photoWork != nil { ProgressView("正在讀取照片中的 QR Code…") }
            Button("確認入帳 NT$\(receipt.total.formatted())") { post(receipt) }
                .buttonStyle(HardButtonStyle(isEnabled: canPost)).disabled(!canPost)
            Button("重新掃描發票", action: openCamera)
                .buttonStyle(HardButtonStyle(fill: SMKColor.card, isEnabled: photoWork == nil && !cameraPending))
                .disabled(photoWork != nil || cameraPending)
            photoPicker
        }
    }

    private func notice(_ message: String) -> some View {
        Text(message).font(SMKFont.caption(13)).foregroundStyle(SMKColor.coral)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func modeButton(_ label: String, itemMode: Bool) -> some View {
        let selected = byItems == itemMode
        return Button { byItems = itemMode } label: {
            Text(label).font(SMKFont.body(14, weight: .semibold))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 6).padding(.vertical, 8)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(selected ? SMKColor.yellow : SMKColor.muted, in: Capsule())
                .overlay(Capsule().strokeBorder(SMKColor.ink, lineWidth: 1.5))
        }
        .buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func categoryRow(_ title: String, detail: String?, selection: Binding<ExpenseCategory?>) -> some View {
        let category = selection.wrappedValue
        return HStack(spacing: 10) {
            Image(systemName: category?.icon ?? "questionmark")
                .font(SMKFont.body(15)).frame(width: 36, height: 36)
                .background(category == nil ? SMKColor.peach : SMKColor.yellow, in: Circle())
                .overlay(Circle().strokeBorder(SMKColor.ink, lineWidth: 1.5))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(SMKFont.body(15, weight: .bold)).fixedSize(horizontal: false, vertical: true)
                if let detail { Text(detail).font(SMKFont.caption()).foregroundStyle(SMKColor.inkMuted) }
            }
            Spacer(minLength: 4)
            Menu {
                ForEach(ExpenseCategory.allCases) { choice in
                    Button { selection.wrappedValue = choice } label: { Label(choice.rawValue, systemImage: choice.icon) }
                }
            } label: {
                HStack(spacing: 4) {
                    Text(category?.rawValue ?? "待確認").font(SMKFont.body(14, weight: .semibold))
                    Image(systemName: "chevron.down").font(SMKFont.caption(10))
                }
                .foregroundStyle(category == nil ? SMKColor.coral : SMKColor.ink)
                .padding(.horizontal, 10).frame(minHeight: 44)
                .background(category == nil ? SMKColor.peach : SMKColor.muted, in: Capsule())
                .overlay(Capsule().strokeBorder(SMKColor.ink, lineWidth: 1.5))
            }
            .accessibilityLabel("\(title)的分類：\(category?.rawValue ?? "待確認")")
        }
        .padding(10).hardCard(radius: 14)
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
