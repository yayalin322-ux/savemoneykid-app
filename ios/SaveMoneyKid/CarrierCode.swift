import Foundation
import SwiftUI
import UIKit

enum CarrierWidgetStyle: String, CaseIterable, Identifiable {
    case photo
    case brand
    case dark
    var id: String { rawValue }
    var title: String {
        switch self {
        case .photo: return "照片底圖"
        case .brand: return "品牌色"
        case .dark: return "深色"
        }
    }
}

enum CarrierCode {
    static let widgetKind = "SaveMoneyKidWidget"
    static let appGroup = "group.tw.savemoneykid.app"

    /// Local syntax check only; it does not confirm account ownership or a registered carrier.
    static func normalize(_ input: String) -> String? {
        let bytes = Array(input.trimmingCharacters(in: .whitespacesAndNewlines).utf8)
        guard bytes.count == 8, bytes.first == 47 else { return nil }
        let up = bytes.map { v -> UInt8 in (97...122).contains(v) ? v - 32 : v }
        guard up.dropFirst().allSatisfy({ (65...90).contains($0) || (48...57).contains($0) || [43, 45, 46].contains($0) }) else { return nil }
        return String(decoding: up, as: UTF8.self)
    }

    private static var sharedDirectory: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup)
    }
    private static var sharedURL: URL? { sharedDirectory?.appendingPathComponent("carrier-widget.txt") }
    private static var photoURL: URL? { sharedDirectory?.appendingPathComponent("carrier-widget-photo.jpg") }
    private static var styleURL: URL? { sharedDirectory?.appendingPathComponent("carrier-widget-style.txt") }

    static func widgetStyle() -> CarrierWidgetStyle {
        guard let url = styleURL, let raw = try? String(contentsOf: url, encoding: .utf8) else { return .photo }
        return CarrierWidgetStyle(rawValue: raw.trimmingCharacters(in: .whitespacesAndNewlines)) ?? .photo
    }

    static func setWidgetStyle(_ style: CarrierWidgetStyle) throws {
        guard let url = styleURL else { throw SharedError.unavailable }
        try Data(style.rawValue.utf8).write(to: url, options: [.atomic, .completeFileProtection])
    }

    static func widgetPhoto() -> Data? {
        guard let photoURL else { return nil }
        return try? Data(contentsOf: photoURL)
    }

    static func setWidgetPhoto(_ image: Data?) throws {
        guard var url = photoURL else { throw SharedError.unavailable }
        guard let image else {
            if FileManager.default.fileExists(atPath: url.path) { try FileManager.default.removeItem(at: url) }
            return
        }
        try image.write(to: url, options: [.atomic, .completeFileProtection])
        var flags = URLResourceValues()
        flags.isExcludedFromBackup = true
        try? url.setResourceValues(flags)
    }

    enum SharedError: Error { case unavailable, invalid }
    static var widgetAvailable: Bool { sharedURL != nil }

    static func widgetPayload() -> String? {
        guard let url = sharedURL, let value = try? String(contentsOf: url, encoding: .utf8) else { return nil }
        return normalize(value)
    }

    static func setWidgetPayload(_ payload: String?) throws {
        guard var url = sharedURL else { throw SharedError.unavailable }
        guard let payload else {
            if FileManager.default.fileExists(atPath: url.path) { try FileManager.default.removeItem(at: url) }
            return
        }
        guard let code = normalize(payload) else { throw SharedError.invalid }
        try Data(code.utf8).write(to: url, options: [.atomic, .completeFileProtection])
        var flags = URLResourceValues()
        flags.isExcludedFromBackup = true
        try? url.setResourceValues(flags)
    }

    private static let patterns: [String] = [
        "212222","222122","222221","121223","121322","131222","122213","122312","132212","221213",
        "221312","231212","112232","122132","122231","113222","123122","123221","223211","221132",
        "221231","213212","223112","312131","311222","321122","321221","312212","322112","322211",
        "212123","212321","232121","111323","131123","131321","112313","132113","132311","211313",
        "231113","231311","112133","112331","132131","113123","113321","133121","313121","211331",
        "231131","213113","213311","213131","311123","311321","331121","312113","312311","332111",
        "314111","221411","431111","111224","111422","121124","121421","141122","141221","112214",
        "112412","122114","122411","142112","142211","241211","221114","413111","241112","134111",
        "111242","121142","121241","114212","124112","124211","411212","421112","421211","212141",
        "214121","412121","111143","111341","131141","114113","114311","411113","411311","113141",
        "114131","311141","411131","211412","211214","211232","2331112"
    ]

    static func modules(_ payload: String) -> [Bool] {
        guard let code = normalize(payload) else { return [] }
        let chars = code.utf8.map { Int($0) - 32 }
        let weighted = chars.enumerated().reduce(104) { $0 + ($1.offset + 1) * $1.element }
        let symbols = [104] + chars + [weighted % 103, 106]
        let quiet = Array(repeating: false, count: 10)
        let bars = symbols.flatMap { symbol -> [Bool] in
            patterns[symbol].enumerated().flatMap { index, width in
                Array(repeating: index % 2 == 0, count: width.wholeNumberValue ?? 0)
            }
        }
        return quiet + bars + quiet
    }
}

struct CarrierBarcode: View {
    let payload: String
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        Canvas { context, size in
            let modules = CarrierCode.modules(payload)
            guard !modules.isEmpty else { return }
            let scale = max(displayScale, 1)
            let px = floor(size.width * scale / CGFloat(modules.count))
            guard px >= 1 else { return }
            let unit = px / scale
            let left = floor((size.width - unit * CGFloat(modules.count)) * scale / 2) / scale
            var bars = Path()
            for (index, dark) in modules.enumerated() where dark {
                bars.addRect(CGRect(x: left + CGFloat(index) * unit, y: 0, width: unit, height: size.height))
            }
            context.fill(bars, with: .color(.black))
        }
        .background(.white)
        .accessibilityLabel("手機載具條碼")
        .privacySensitive()
    }
}


// MARK: - 小工具版面（小工具 target 與 App 內預覽共用，確保看到的與桌面一致）
enum CarrierWidgetColors {
    static let ink = Color(red: 0.27, green: 0.23, blue: 0.20)
    static let yellow = Color(red: 0.96, green: 0.80, blue: 0.32)
    static let peach = Color(red: 0.93, green: 0.60, blue: 0.55)
    static let cream = Color(red: 0.97, green: 0.86, blue: 0.65)
    static let darkPaper = Color(red: 0.14, green: 0.11, blue: 0.09)

    static func background(_ style: CarrierWidgetStyle, dark: Bool) -> Color {
        switch style {
        case .photo: return dark ? darkPaper : .white
        case .brand: return yellow
        case .dark: return ink
        }
    }
}

struct CarrierWidgetContentView: View {
    let payload: String
    let photo: Data?
    let style: CarrierWidgetStyle
    var small: Bool = false
    @Environment(\.colorScheme) private var colorScheme

    private var isDark: Bool { colorScheme == .dark }
    private var codeColor: Color {
        switch style {
        case .dark: return CarrierWidgetColors.yellow
        case .brand: return CarrierWidgetColors.ink
        case .photo: return isDark ? CarrierWidgetColors.cream : CarrierWidgetColors.ink
        }
    }

    var body: some View {
        switch style {
        case .photo: photoStyle
        case .brand: brandStyle
        case .dark: darkStyle
        }
    }

    private var photoStyle: some View {
        VStack(spacing: 6) {
            photoBox(height: small ? 46 : 70)
            barcodeCard
            codeText
        }
    }

    private var brandStyle: some View {
        VStack(spacing: 5) {
            HStack {
                if let photo, let img = UIImage(data: photo) {
                    Image(uiImage: img).resizable().scaledToFill()
                        .frame(width: 30, height: 30).clipShape(Circle())
                        .overlay(Circle().stroke(CarrierWidgetColors.ink, lineWidth: 1.5))
                        .privacySensitive().accessibilityHidden(true)
                } else {
                    Circle().fill(Color(red: 0.98, green: 0.89, blue: 0.86))
                        .overlay(Circle().stroke(CarrierWidgetColors.ink, lineWidth: 1.5))
                        .frame(width: 26, height: 26)
                }
                Spacer(minLength: 0)
            }
            barcodeCard.borderCard()
            codeText
        }
    }

    private var darkStyle: some View {
        VStack(spacing: 5) {
            if let photo, let img = UIImage(data: photo) {
                Image(uiImage: img).resizable().scaledToFill()
                    .frame(maxWidth: .infinity)
                    .frame(height: small ? 28 : 42)
                    .clipped()
                    .clipShape(RoundedRectangle(cornerRadius: 7))
                    .privacySensitive().accessibilityHidden(true)
            } else {
                RoundedRectangle(cornerRadius: 7)
                    .fill(LinearGradient(colors: [CarrierWidgetColors.yellow, CarrierWidgetColors.peach],
                                         startPoint: .leading, endPoint: .trailing))
                    .frame(height: small ? 28 : 42)
            }
            barcodeCard
            codeText
        }
    }

    private var barcodeCard: some View {
        CarrierBarcode(payload: payload)
            .frame(height: small ? 42 : 48)
            .padding(.horizontal, 8).padding(.vertical, 5)
            .background(Color.white, in: RoundedRectangle(cornerRadius: 8))
            .privacySensitive()
    }

    private var codeText: some View {
        Text(payload)
            .font(.system(size: 10, weight: .semibold, design: .monospaced))
            .foregroundStyle(codeColor)
            .privacySensitive()
    }

    private func photoBox(height: CGFloat) -> some View {
        // 先固定高度再量幾何，照片才會按比例填滿裁切、不變形。
        GeometryReader { geo in
            Group {
                if let photo, let img = UIImage(data: photo) {
                    Image(uiImage: img).resizable().scaledToFill()
                        .frame(width: geo.size.width, height: geo.size.height)
                        .clipped()
                }
            }
            .privacySensitive().accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .background(
            LinearGradient(colors: [CarrierWidgetColors.cream, CarrierWidgetColors.peach],
                           startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: 9)
        )
        .clipShape(RoundedRectangle(cornerRadius: 9))
    }
}

private extension View {
    func borderCard() -> some View {
        overlay(RoundedRectangle(cornerRadius: 8).stroke(CarrierWidgetColors.ink, lineWidth: 1.5))
    }
}
