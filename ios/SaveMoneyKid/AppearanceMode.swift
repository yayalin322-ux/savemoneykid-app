/// Standalone device preference; intentionally outside recommendation/account sync.
enum AppearanceMode: String, CaseIterable, Identifiable {
    static let storageKey = "smk.appearanceMode.v1"
    case system, light, dark

    var id: String { rawValue }

    static func resolve(_ saved: String) -> Self { Self(rawValue: saved) ?? .system }

    var title: String {
        switch self {
        case .system: return "隨系統"
        case .light: return "淺色"
        case .dark: return "深色"
        }
    }

    var icon: String {
        switch self {
        case .system: return "circle.lefthalf.filled"
        case .light: return "sun.max"
        case .dark: return "moon.stars"
        }
    }
}
