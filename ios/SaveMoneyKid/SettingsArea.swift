/// Stable routes for the settings landing page; labels are display-only.
enum SettingsArea: String, CaseIterable, Identifiable {
    case account, appearance, privacy, ledger, notifications, recommendations, data, support
    static let personal: [Self] = [.account, .appearance, .privacy]
    static let everyday: [Self] = [.ledger, .notifications, .recommendations]
    static let resources: [Self] = [.data, .support]
    var id: String { rawValue }

    var title: String {
        switch self {
        case .account: return "帳號"
        case .appearance: return "外觀與動畫"
        case .privacy: return "隱私與安全"
        case .ledger: return "記帳"
        case .notifications: return "通知"
        case .recommendations: return "首頁與好康偏好"
        case .data: return "資料"
        case .support: return "幫助與關於"
        }
    }

    var detail: String {
        switch self {
        case .account: return "登入、基本資料、刪除帳號"
        case .appearance: return "深色、淺色、隨系統"
        case .privacy: return "Face ID、App 密碼"
        case .ledger: return "常用分類與每月預算"
        case .notifications: return "降價與記帳提醒"
        case .recommendations: return "推薦目標、分類與排序"
        case .data: return "本機資料、隱私政策與條款"
        case .support: return "問題回報、常見問題、版本資訊"
        }
    }

    var icon: String {
        switch self {
        case .account: return "person.crop.circle"
        case .appearance: return "paintbrush"
        case .privacy: return "lock.shield"
        case .ledger: return "list.bullet.rectangle"
        case .notifications: return "bell"
        case .recommendations: return "slider.horizontal.3"
        case .data: return "externaldrive"
        case .support: return "questionmark.bubble"
        }
    }
}
