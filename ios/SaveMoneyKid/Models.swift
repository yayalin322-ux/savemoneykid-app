import Foundation

// MARK: - 資料模型
// 原型階段:全部資料只存在本機(UserDefaults / App Group),不連伺服器。

// MARK: 使用目標(第一題)
/// 第一次打開 App 先問「為什麼下載」。
/// 這個答案決定首頁區塊排序,之後可在設定改。
enum UserGoal: String, Codable, CaseIterable, Identifiable {
    case saveMoney   // 想省錢:先看比價、直接省
    case findDeals   // 想挖好康:先看新上架、限時優惠

    var id: String { rawValue }

    var title: String {
        switch self {
        case .saveMoney: return "想省錢"
        case .findDeals: return "想挖好康"
        }
    }

    var subtitle: String {
        switch self {
        case .saveMoney: return "先看價格走勢,確定現在買不貴"
        case .findDeals: return "先看新上架和限時優惠"
        }
    }
}

// MARK: 商品
struct PriceEvent: Codable, Hashable {
    var date: Date
    var price: Int
}

struct Product: Identifiable, Codable, Hashable {
    let id: String
    var name: String
    var category: String
    var price: Int
    var averagePrice: Int
    var lowestPrice: Int
    var highestPrice: Int
    var isHistoryLow: Bool
    var isNew: Bool
    var isTimeLimited: Bool
    /// 價格走勢(舊到新),由 API 的 sparkline30d 提供
    var priceHistory: [Int]
    /// 酷澎分潤連結,由正式商品 API 提供;nil 時購買按鈕保持停用。
    var affiliateURL: URL?
    /// 商品圖(酷澎 CDN),由 API 提供。
    var imageURL: URL?
    /// 站內商品頁 slug,分享好康用(savemoneykid 網站頁面,不是酷澎連結)。
    var pageSlug: String? = nil
    /// 站內商品頁連結 https://savemoneykid.yayalin.com/products/<slug>(已驗證頁面存在且有商品內容)。
    var pageURL: URL? {
        guard let pageSlug, !pageSlug.isEmpty,
              let encoded = pageSlug.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) else { return nil }
        return URL(string: "https://savemoneykid.yayalin.com/products/\(encoded)")
    }
    /// API 上次查價時間。
    var lastPriceCheckedAt: Date?
    /// 有日期的價格紀錄（舊到新），好康日曆用。
    var ageRestricted: Bool? = nil
    var priceEvents: [PriceEvent] = []

    var dropFromHighPercent: Int {
        guard highestPrice > 0 else { return 0 }
        return max(0, Int((1.0 - Double(price) / Double(highestPrice)) * 100))
    }

    var belowAveragePercent: Int {
        guard averagePrice > 0 else { return 0 }
        return max(0, Int((1.0 - Double(price) / Double(averagePrice)) * 100))
    }
}

enum CatalogPreference: String, CaseIterable, Codable, Identifiable {
    case recommended = "依我的偏好推薦"
    case lowerPrice = "先看低價商品"
    var id: String { rawValue }
}

// MARK: 偏好與問答結果
struct UserPreferences: Codable {
    var goal: UserGoal?
    var featuredTopic: DealTopic?
    var catalogPreference: CatalogPreference?
    var quickExpenseCategory: ExpenseCategory?
    var categories: [String] = []
    var monthlyBudget: Int? = nil
    var keywords: String = ""
    var didSkipOnboarding: Bool = false
    /// 每天記帳提醒（本機通知）;nil 當作關。
    var ledgerReminder: Bool? = nil
    /// 降價自動通知;nil 當作開（預設開）。
    var priceDropNotifications: Bool? = nil
    /// 減少動畫效果;true 時彈出與過場直接切換。
    var reduceAnimations: Bool? = nil

    static let allCategories = [
        "美妝保養", "3C 家電", "居家生活", "服飾內著", "食品飲料", "母嬰用品"
    ]

    static let storageKey = "smk.preferences.v1"

    static func load() -> UserPreferences {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let prefs = try? JSONDecoder().decode(UserPreferences.self, from: data)
        else { return UserPreferences() }
        return prefs
    }

    func save() {
        if let data = try? JSONEncoder().encode(self) {
            UserDefaults.standard.set(data, forKey: Self.storageKey)
        }
    }
}

// MARK: 首頁排序(透明的初始演算法)
/// 規則寫在明處,之後要換成正式演算法時,這裡是唯一要改的地方。
enum HomeRanking {
    /// 依第一題答案決定區塊順序。跳過或沒答:省錢區塊在前。
    static func sectionOrder(for prefs: UserPreferences) -> [HomeSection.Kind] {
        switch prefs.goal {
        case .findDeals:
            return [.newDeals, .savings]
        case .saveMoney, nil:
            return [.savings, .newDeals]
        }
    }

    /// 每個區塊內的商品排序。
    static func sort(_ products: [Product], in kind: HomeSection.Kind,
                     prefs: UserPreferences) -> [Product] {
        let filtered: [Product]
        switch kind {
        case .savings:
            filtered = products.filter { $0.isHistoryLow || $0.belowAveragePercent > 0 }
        case .newDeals:
            filtered = products.filter { $0.isNew || $0.isTimeLimited }
        }
        // 有選分類的話,選過的分類排前面。
        let chosen = Set(prefs.categories)
        return filtered.sorted { a, b in
            let aHit = chosen.contains(a.category)
            let bHit = chosen.contains(b.category)
            if aHit != bHit { return aHit }
            switch kind {
            case .savings:
                return a.belowAveragePercent > b.belowAveragePercent
            case .newDeals:
                if a.isTimeLimited != b.isTimeLimited { return a.isTimeLimited }
                return a.price < b.price
            }
        }
    }
}

struct HomeSection: Identifiable {
    enum Kind: String {
        case savings, newDeals

        var title: String {
            switch self {
            case .savings: return "現在買划算"
            case .newDeals: return "新上架與限時"
            }
        }

        var note: String {
            switch self {
            case .savings: return "依低於均價幅度排序"
            case .newDeals: return "依限時優先、價格排序"
            }
        }
    }

    var kind: Kind
    var products: [Product]
    var id: String { kind.rawValue }
}
