import SwiftUI

// MARK: - 省錢屁孩日記 設計系統
// 對齊 savemoneykid.yayalin.com 的視覺語言:
// 暖米色紙底、深墨描邊(2pt)、硬式投影、黃色主強調、珊瑚紅次強調。
// 圓體感受用 .rounded 字重近似網站的 Huninn 圓體。

extension Color {
    init(hex: UInt, alpha: Double = 1.0) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: alpha
        )
    }
}

enum SMKColor {
    static let paper      = Color(hex: 0xFFFAF0) // --bg-paper
    static let card       = Color(hex: 0xFFFEF9) // --bg-card
    static let muted      = Color(hex: 0xF4EBDD) // --bg-muted
    static let ink        = Color(hex: 0x463A32) // --ink
    static let inkMuted   = Color(hex: 0x75685F) // --ink-muted
    static let yellow     = Color(hex: 0xF5CD52) // --accent-yellow
    static let coral      = Color(hex: 0x8F3E39) // --accent-coral
    static let peach      = Color(hex: 0xFBE4DC) // --accent-peach
}

enum SMKFont {
    static func title(_ size: CGFloat = 28) -> Font {
        .system(size: size, weight: .heavy, design: .rounded)
    }
    static func heading(_ size: CGFloat = 20) -> Font {
        .system(size: size, weight: .bold, design: .rounded)
    }
    static func body(_ size: CGFloat = 16, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }
    static func caption(_ size: CGFloat = 12) -> Font {
        .system(size: size, weight: .medium, design: .rounded)
    }
}

// 硬式卡片: 2pt 描邊 + 3/4pt 位移實心投影,對齊網站 --border-line / --shadow-hard
struct HardCard: ViewModifier {
    var fill: Color = SMKColor.card
    var radius: CGFloat = 16

    func body(content: Content) -> some View {
        content
            .background(fill)
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .stroke(SMKColor.ink, lineWidth: 2)
            )
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(SMKColor.ink)
                    .offset(x: 3, y: 4)
            )
    }
}

extension View {
    func hardCard(fill: Color = SMKColor.card, radius: CGFloat = 16) -> some View {
        modifier(HardCard(fill: fill, radius: radius))
    }
}

// 硬式按鈕: 黃底、按下時投影消失(像網站按鈕的壓下效果)
struct HardButtonStyle: ButtonStyle {
    var fill: Color = SMKColor.yellow
    var isEnabled: Bool = true

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(SMKFont.body(16, weight: .bold))
            .foregroundStyle(isEnabled ? SMKColor.ink : SMKColor.inkMuted)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(isEnabled ? fill : SMKColor.muted)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(SMKColor.ink, lineWidth: 2)
            )
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(SMKColor.ink)
                    .offset(x: configuration.isPressed ? 0 : 3,
                            y: configuration.isPressed ? 0 : 4)
            )
            .offset(x: configuration.isPressed ? 3 : 0,
                    y: configuration.isPressed ? 4 : 0)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}
