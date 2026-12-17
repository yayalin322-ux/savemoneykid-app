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

extension UIColor {
    convenience init(hex: UInt, alpha: Double = 1.0) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255,
                  green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255,
                  alpha: alpha)
    }
    static func adaptive(light: UInt, dark: UInt) -> UIColor {
        UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light) }
    }
}

enum SMKColor {
    // 跟系統深色／淺色模式切換；黃色主強調兩模式相同。
    static let paper      = Color(uiColor: .adaptive(light: 0xFFFAF0, dark: 0x241C16)) // --bg-paper
    static let card       = Color(uiColor: .adaptive(light: 0xFFFEF9, dark: 0x2E251D)) // --bg-card
    static let muted      = Color(uiColor: .adaptive(light: 0xF4EBDD, dark: 0x352A21)) // --bg-muted
    static let ink        = Color(uiColor: .adaptive(light: 0x463A32, dark: 0xF2E9DF)) // --ink
    static let inkMuted   = Color(uiColor: .adaptive(light: 0x75685F, dark: 0xB4A494)) // --ink-muted
    static let yellow     = Color(hex: 0xF5CD52) // --accent-yellow
    static let onYellow   = Color(hex: 0x463A32) // contrast on fixed yellow in either scheme
    static let coral      = Color(uiColor: .adaptive(light: 0x8F3E39, dark: 0xE2907F)) // --accent-coral
    static let peach      = Color(uiColor: .adaptive(light: 0xFBE4DC, dark: 0x3C2A23)) // --accent-peach
    /// 硬式投影：淺色用墨色，深色用純黑。
    static let shadow     = Color(uiColor: .adaptive(light: 0x463A32, dark: 0x000000))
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
            .background(fill, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .stroke(SMKColor.ink, lineWidth: 2)
            )
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(SMKColor.shadow)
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
extension Animation {
    /// Spotify 式滑順彈性:畫面切換、卡片互動統一用這個。
    static let smkSpring = Animation.spring(response: 0.35, dampingFraction: 0.82)
    /// 按壓回彈:按鈕按下時的快速彈性。
    static let smkPress = Animation.spring(response: 0.22, dampingFraction: 0.6)
    /// 彈出層:轉盤、提示文字等從 0.5 倍淡入彈出。
    static let smkPop = Animation.spring(response: 0.32, dampingFraction: 0.68)
    /// 設定裡開了「減少動畫效果」時回 nil(停用)。
    static var popIfEnabled: Animation? { UserPreferences.load().reduceAnimations == true ? nil : .smkPop }
    static var springIfEnabled: Animation? { UserPreferences.load().reduceAnimations == true ? nil : .smkSpring }
}

struct HardButtonStyle: ButtonStyle {
    var fill: Color = SMKColor.yellow
    var isEnabled: Bool = true
    var enabledInk: Color? = nil

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(SMKFont.body(16, weight: .bold))
            .foregroundStyle(isEnabled ? (enabledInk ?? SMKColor.ink) : SMKColor.inkMuted)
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
                    .fill(SMKColor.shadow)
                    .offset(x: configuration.isPressed ? 0 : 3,
                            y: configuration.isPressed ? 0 : 4)
            )
            .offset(x: configuration.isPressed ? 3 : 0,
                    y: configuration.isPressed ? 4 : 0)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.smkPress, value: configuration.isPressed)
    }
}

// MARK: - 左滑移除:所有列表資料共用(購物車、支出明細等);滑過門檻直接刪,沒過就彈回
struct SwipeToRemove<Content: View>: View {
    let remove: () -> Void
    @ViewBuilder var content: Content
    @State private var offset: CGFloat = 0

    var body: some View {
        ZStack(alignment: .trailing) {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(SMKColor.coral)
                .overlay(alignment: .trailing) {
                    Image(systemName: "trash.fill").foregroundStyle(.white)
                        .padding(.trailing, 24)
                }
                .opacity(min(1, Double(-offset) / 36))
            content
                .offset(x: min(0, offset))
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 8)
                        .onChanged { gesture in
                            guard abs(gesture.translation.width) > abs(gesture.translation.height) else { return }
                            offset = min(0, gesture.translation.width)
                        }
                        .onEnded { _ in
                            if offset < -88 {
                                withAnimation(.smkSpring) { remove() }
                                offset = 0
                            } else {
                                withAnimation(.smkSpring) { offset = 0 }
                            }
                        }
                )
        }
    }
}
