import SwiftUI
import WidgetKit
import PhotosUI
import UIKit
import ImageIO

struct CarrierView: View {
    @AppStorage("smk.carrierCode") private var saved = ""
    @State private var draft = ""
    @State private var editing = false
    @State private var widgetShowing = false
    @State private var confirmDisplay = false
    @State private var problem: String?
    @State private var photoChoice: PhotosPickerItem?
    @State private var cropItem: CarrierCropItem?
    @State private var hasPhoto = false
    @State private var widgetStyle: CarrierWidgetStyle = .photo
    @State private var photoData: Data?
    private var carrier: String? { CarrierCode.normalize(saved) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if editing || carrier == nil {
                    inputCard
                } else if let carrier {
                    VStack(spacing: 0) {
                        if let photoData, let img = UIImage(data: photoData) {
                            Image(uiImage: img).resizable().scaledToFill()
                                .frame(maxWidth: .infinity).frame(height: 200)
                                .clipped()
                                .privacySensitive().accessibilityHidden(true)
                        }
                        VStack(spacing: 8) {
                            CarrierBarcode(payload: carrier).frame(height: 96)
                            Text(carrier).font(.system(.body, design: .monospaced).weight(.bold)).privacySensitive()
                        }
                        .padding(15).frame(maxWidth: .infinity).background(Color.white)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .hardCard()
                    Button("修改載具") { draft = carrier; editing = true }.frame(minHeight: 44)
                }
                widgetCard
                styleCard
                if carrier != nil, CarrierCode.widgetAvailable {
                    previewCard
                }
                if let problem { Text(problem).font(SMKFont.body(14)).foregroundStyle(SMKColor.coral) }
            }
            .foregroundStyle(SMKColor.ink).padding(16).padding(.bottom, 28)
        }
        .background(SMKColor.paper.ignoresSafeArea())
        .onAppear {
            widgetShowing = CarrierCode.widgetPayload() != nil
            photoData = CarrierCode.widgetPhoto()
            hasPhoto = photoData != nil
            widgetStyle = CarrierCode.widgetStyle()
        }
        // 注意:不能監 itemIdentifier——某些來源的照片它是 nil,選了永遠不觸發(之前「選了沒更新」的主因)。
        .onChange(of: photoChoice) { _, newItem in
            guard let newItem else { return }
            photoChoice = nil // 先清掉,之後重選同一張也會再觸發
            Task { await prepareCrop(newItem) }
        }
        .sheet(item: $cropItem) { item in
            CarrierPhotoCropView(image: item.image) { cropped in
                cropItem = nil
                saveCropped(cropped)
            } onCancel: {
                cropItem = nil
            }
        }
        .alert("在主畫面顯示條碼？", isPresented: $confirmDisplay) {
            Button("取消", role: .cancel) {}
            Button("顯示條碼") { setDisplay(true) }
        } message: {
            Text("看到這支手機主畫面的人也能看見載具條碼。你可以隨時關閉或移除小工具。")
        }
    }

    private var inputCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("輸入你的手機載具").font(SMKFont.heading(17))
            Text("斜線 / 開頭，加上 7 個半形英數或 +、-、.。請與財政部載具核對。")
                .font(SMKFont.caption(13)).foregroundStyle(SMKColor.inkMuted)
            TextField("手機載具條碼", text: $draft)
                .textInputAutocapitalization(.characters).autocorrectionDisabled()
                .keyboardType(.asciiCapable).textFieldStyle(.roundedBorder)
            let valid = CarrierCode.normalize(draft) != nil
            Button("儲存載具", action: saveCarrier).buttonStyle(HardButtonStyle(isEnabled: valid)).disabled(!valid)
            if editing { Button("取消修改") { editing = false; draft = "" }.frame(minHeight: 44) }
        }.padding(14).hardCard()
    }

    private var widgetCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Toggle("在主畫面顯示條碼", isOn: Binding(
                get: { widgetShowing }, set: { if $0 { confirmDisplay = true } else { setDisplay(false) } }
            )).disabled(carrier == nil || !CarrierCode.widgetAvailable)
            Text("開啟後，再把「手機載具」小工具加到主畫面。看到主畫面的人也能看見條碼。").font(SMKFont.caption(13))
            if !CarrierCode.widgetAvailable {
                Text("目前無法啟用小工具，可先用 App 內條碼。").font(SMKFont.caption())
            } else {
                PhotosPicker(selection: $photoChoice, matching: .images) {
                    Label(hasPhoto ? "更換小工具照片" : "選擇小工具照片（可略過）", systemImage: "photo")
                        .frame(minHeight: 44)
                }
                Text("只將選到的照片縮小後存在本機。選完會自動裁成滿版,還能拖移、縮放調整。")
                    .font(SMKFont.caption()).foregroundStyle(SMKColor.inkMuted)
                if hasPhoto { Button("移除小工具照片", role: .destructive, action: removePhoto).frame(minHeight: 44) }
                Text("桌面更新時間由 iOS 決定。若要立即遮住條碼，請先移除小工具。")
                    .font(SMKFont.caption()).foregroundStyle(SMKColor.inkMuted)
            }
        }.padding(14).hardCard(fill: SMKColor.peach)
    }

    private var styleCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("小工具外觀").font(SMKFont.heading(17))
            HStack(spacing: 10) {
                ForEach(CarrierWidgetStyle.allCases) { style in
                    Button { chooseStyle(style) } label: {
                        VStack(spacing: 4) {
                            RoundedRectangle(cornerRadius: 7)
                                .fill(.white.opacity(0.001))
                                .frame(height: 34).frame(maxWidth: .infinity)
                                .background(stylePreview(style))
                                .clipShape(RoundedRectangle(cornerRadius: 7))
                                .overlay(RoundedRectangle(cornerRadius: 7)
                                    .stroke(widgetStyle == style ? SMKColor.coral : SMKColor.muted,
                                            lineWidth: widgetStyle == style ? 2.5 : 1))
                            Text(style.title).font(SMKFont.caption(12))
                        }
                    }
                    .buttonStyle(.plain).frame(minHeight: 44)
                    .accessibilityAddTraits(widgetStyle == style ? .isSelected : [])
                }
            }
            Text("照片滿版、不留邊緣；條碼一律白底黑條貼在下方。")
                .font(SMKFont.caption()).foregroundStyle(SMKColor.inkMuted)
        }
        .padding(14).hardCard()
        .disabled(!CarrierCode.widgetAvailable)
        .opacity(CarrierCode.widgetAvailable ? 1 : 0.6)
    }

    @ViewBuilder private func stylePreview(_ style: CarrierWidgetStyle) -> some View {
        switch style {
        case .photo:
            LinearGradient(colors: [Color(red: 0.97, green: 0.86, blue: 0.65), Color(red: 0.93, green: 0.60, blue: 0.55)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
        case .brand: Color(red: 0.96, green: 0.80, blue: 0.32)
        case .dark: Color(red: 0.27, green: 0.23, blue: 0.20)
        }
    }

    // 與桌面小工具同一個版面元件：在 App 裡先看過會顯示的樣子
    private var previewCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("小工具預覽").font(SMKFont.heading(17))
            if let carrier {
                widgetPreview(payload: carrier, size: .small)
                widgetPreview(payload: carrier, size: .medium)
                widgetPreview(payload: carrier, size: .large)
                Text("這裡顯示的樣子就是桌面小工具的樣子（小、中、大三種尺寸都有條碼）；照片沒出現的話，請重新選一次照片。")
                    .font(SMKFont.caption()).foregroundStyle(SMKColor.inkMuted)
            }
        }
        .padding(14).hardCard()
    }

    private func widgetPreview(payload: String, size: CarrierWidgetSize) -> some View {
        CarrierWidgetContentView(payload: payload, photo: photoData, style: widgetStyle, size: size)
            .frame(maxWidth: size == .small ? 155 : .infinity)
            .frame(height: size == .large ? 330 : 158)
            .background(CarrierWidgetColors.background(widgetStyle, dark: false))
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(SMKColor.ink, lineWidth: 1.5))
    }

    private func chooseStyle(_ style: CarrierWidgetStyle) {
        do {
            try CarrierCode.setWidgetStyle(style)
            widgetStyle = style
            problem = nil
            WidgetCenter.shared.reloadTimelines(ofKind: CarrierCode.widgetKind)
        } catch { problem = "沒有儲存外觀設定，請再試一次。" }
    }

    /// 選完照片先縮到編輯用大小,開裁切畫面(自動滿版置中,可手動調)。
    private func prepareCrop(_ item: PhotosPickerItem) async {
        guard let data = try? await item.loadTransferable(type: Data.self), !data.isEmpty, data.count <= 25_000_000,
              let source = CGImageSourceCreateWithData(data as CFData, nil),
              let thumb = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: 1600
              ] as CFDictionary)
        else {
            if !Task.isCancelled { problem = "讀不到這張照片，請試試較小的靜態照片。" }
            return
        }
        guard !Task.isCancelled else { return }
        problem = nil
        cropItem = CarrierCropItem(image: UIImage(cgImage: thumb))
    }

    /// 裁切完成:存進 App Group,更新預覽卡並請小工具重整。
    private func saveCropped(_ data: Data) {
        do {
            try CarrierCode.setWidgetPhoto(data)
            photoData = data
            hasPhoto = true
            problem = nil
            WidgetCenter.shared.reloadTimelines(ofKind: CarrierCode.widgetKind)
        } catch {
            problem = "沒有儲存照片，請再試一次。"
        }
    }

    private func removePhoto() {
        photoChoice = nil
        do {
            try CarrierCode.setWidgetPhoto(nil)
            photoData = nil
            hasPhoto = false
            problem = nil
            WidgetCenter.shared.reloadTimelines(ofKind: CarrierCode.widgetKind)
        } catch { problem = "未能移除照片。若要立即遮住，請先移除主畫面小工具。" }
    }

    private func saveCarrier() {
        guard let value = CarrierCode.normalize(draft) else { return }
        if widgetShowing {
            do { try CarrierCode.setWidgetPayload(value) }
            catch { problem = "沒有更新成功，主畫面可能仍顯示原條碼。請再試一次或先移除小工具。"; return }
            WidgetCenter.shared.reloadTimelines(ofKind: CarrierCode.widgetKind)
        }
        saved = value
        draft = ""
        editing = false
        problem = nil
    }

    private func setDisplay(_ show: Bool) {
        if show && carrier == nil { return }
        do {
            try CarrierCode.setWidgetPayload(show ? carrier : nil)
            widgetShowing = show
            problem = nil
            WidgetCenter.shared.reloadTimelines(ofKind: CarrierCode.widgetKind)
        } catch {
            problem = show ? "沒有開啟成功，先用 App 內條碼。" : "沒有關閉成功。請先移除主畫面小工具。"
        }
    }
}

/// 裁切 sheet 的 identifiable 包裝。
struct CarrierCropItem: Identifiable {
    let id = UUID()
    let image: UIImage
}

// MARK: - 小工具照片裁切:開啟時自動滿版置中;可拖移位置、兩指縮放;輸出 1080×1080 JPEG
// 方形裁切對小/大尺寸剛好滿版;中尺寸顯示時再依 scaledToFill 取中段。
struct CarrierPhotoCropView: View {
    let image: UIImage
    let onSave: (Data) -> Void
    let onCancel: () -> Void

    @State private var scale: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var side: CGFloat = 300
    @GestureState private var dragOffset: CGSize = .zero
    @GestureState private var pinchScale: CGFloat = 1
    private var totalScale: CGFloat { scale * pinchScale }
    private var totalOffset: CGSize {
        CGSize(width: offset.width + dragOffset.width, height: offset.height + dragOffset.height)
    }
    /// 讓圖片剛好填滿方形框的基礎倍率。
    private var base: CGFloat { side / min(image.size.width, image.size.height) }
    private var displaySize: CGSize {
        CGSize(width: image.size.width * base * totalScale,
               height: image.size.height * base * totalScale)
    }

    var body: some View {
        VStack(spacing: 16) {
            Text("調整小工具照片").font(SMKFont.heading(18))
            Text("拖移位置、兩指縮放；白色條碼會蓋在照片最下方。")
                .font(SMKFont.caption()).foregroundStyle(SMKColor.inkMuted)
            ZStack {
                SMKColor.ink
                Image(uiImage: image)
                    .resizable()
                    .frame(width: displaySize.width, height: displaySize.height)
                    .offset(totalOffset)
                    .gesture(dragGesture)
                    .gesture(magnifyGesture)
                // 條碼位置提示
                VStack {
                    Spacer(minLength: 0)
                    Rectangle().fill(Color.white.opacity(0.85))
                        .frame(height: side * 0.22)
                        .overlay { Text("條碼會在這裡").font(SMKFont.caption(11)).foregroundStyle(SMKColor.inkMuted) }
                        .allowsHitTesting(false)
                }
            }
            .frame(width: side, height: side)
            .clipped()
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(SMKColor.ink, lineWidth: 2))
            HStack(spacing: 12) {
                Button("重新選照片", action: onCancel)
                    .buttonStyle(HardButtonStyle(fill: SMKColor.card))
                Button("使用這個裁切") {
                    if let data = renderCropped() { onSave(data) }
                }
                .buttonStyle(HardButtonStyle())
            }
        }
        .padding(16).padding(.bottom, 24)
        .background(SMKColor.paper.ignoresSafeArea())
        .background(
            GeometryReader { geo in
                Color.clear.onAppear { side = min(geo.size.width - 48, 340) }
            }
        )
    }

    private var dragGesture: some Gesture {
        DragGesture()
            .updating($dragOffset) { value, state, _ in state = value.translation }
            .onEnded { value in
                offset = clamped(CGSize(width: offset.width + value.translation.width,
                                        height: offset.height + value.translation.height),
                                 scale: scale)
            }
    }

    private var magnifyGesture: some Gesture {
        MagnifyGesture()
            .updating($pinchScale) { value, state, _ in state = value.magnification }
            .onEnded { value in
                let next = min(max(scale * value.magnification, 1), 8)
                scale = next
                offset = clamped(offset, scale: next)
            }
    }

    /// 不讓圖片移出框外(永遠蓋滿)。
    private func clamped(_ candidate: CGSize, scale: CGFloat) -> CGSize {
        let w = image.size.width * base * scale
        let h = image.size.height * base * scale
        let maxX = max((w - side) / 2, 0)
        let maxY = max((h - side) / 2, 0)
        return CGSize(width: min(max(candidate.width, -maxX), maxX),
                      height: min(max(candidate.height, -maxY), maxY))
    }

    /// 把目前看到的方形區域輸出成 1080×1080 JPEG。
    private func renderCropped() -> Data? {
        let appliedScale = totalScale
        let appliedOffset = clamped(totalOffset, scale: appliedScale)
        let factor = base * appliedScale // 影像點 → 畫面點
        let cropPoints = side / factor   // 可見方形在影像點的邊長
        let originX = ((displaySize.width - side) / 2 - appliedOffset.width) / factor
        let originY = ((displaySize.height - side) / 2 - appliedOffset.height) / factor
        let out: CGFloat = 1080
        let k = out / cropPoints
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: out, height: out), format: format)
        let result = renderer.image { _ in
            image.draw(in: CGRect(x: -originX * k, y: -originY * k,
                                  width: image.size.width * k, height: image.size.height * k))
        }
        return result.jpegData(compressionQuality: 0.8)
    }
}
