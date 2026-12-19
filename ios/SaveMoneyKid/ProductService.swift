import Foundation
import UserNotifications

// The birth date is transient. Keep only an on-device display choice, outside device backup.
enum LocalCatalogAge {
    private static let cjk = try! NSRegularExpression(pattern: #"情[趣慾欲]|成人(用品|玩具|專區|专区)|保[險险]套|避孕套|安全套|杜蕾斯|岡本|冈本|跳蛋|飛機杯|飞机杯|按摩棒|潤滑[液劑剂]|助性|精趣|自慰|色情|裸體|裸露|酒類|酒类|酒精飲料|葡萄酒|威士忌|白蘭地|啤酒|伏特加|琴酒|龍舌蘭|蘭姆酒|清酒|燒酎|威末酒|氣泡酒|香檳|高粱酒|米酒|菸品|煙草|烟草|香菸|香煙|香烟|電子[菸煙烟]|雪茄|大麻|槍械|枪械|真槍|博[弈奕]|賭[博場]|赌[博场]|運動彩券|运动彩票|18禁|十八禁|18歲以上|18岁以上|未滿18|未满18|未成年請勿"#)
    private static let latin = try! NSRegularExpression(pattern: #"(?<![\p{L}\p{N}])(?:18\s*\+|adults?[-\s]+only|sex[-\s]+toys?|lube|lubricants?|condoms?|durex|masturbat\w*|vibrators?|dildos?|porn\w*|tobacco|cigarettes?|vapes?|cigars?|whisk(?:e)?y|vodka|tequila|beer|wine|champagne|casino|firearms?)(?![\p{L}\p{N}])"#, options: .caseInsensitive)
    private static let separators = try! NSRegularExpression(pattern: #"[\p{Z}\p{P}\p{Cf}]"#)
    static var calendar: Calendar {
        var result = Calendar(identifier: .gregorian)
        result.timeZone = TimeZone(identifier: "Asia/Taipei")!
        return result
    }
    static func adult(_ birth: Date?, now: Date = Date()) -> Bool {
        guard let birth else { return false }
        let cal = calendar, born = cal.startOfDay(for: birth), today = cal.startOfDay(for: now)
        guard let oldest = cal.date(byAdding: .year, value: -120, to: today), born >= oldest, born <= today,
              let eighteenth = cal.date(byAdding: .year, value: 18, to: born) else { return false }
        return eighteenth <= today
    }
    static func restricted(_ fields: String?...) -> Bool {
        for case let field? in fields {
            let normalized = field.precomposedStringWithCompatibilityMapping.lowercased()
            let span = NSRange(normalized.startIndex..., in: normalized)
            let compact = separators.stringByReplacingMatches(in: normalized, range: span, withTemplate: "")
            if latin.firstMatch(in: normalized, range: span) != nil ||
               cjk.firstMatch(in: compact, range: NSRange(compact.startIndex..., in: compact)) != nil { return true }
        }
        return false
    }
    private static func directory() throws -> URL {
        try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
            .appendingPathComponent("LocalCatalogAge", isDirectory: true)
    }
    static func choice() -> Bool? {
        guard let directory = try? directory(), let value = try? String(contentsOf: directory.appendingPathComponent("choice"), encoding: .utf8) else { return nil }
        switch value { case "adult": return true; case "restricted": return false; default: return nil }
    }
    static func save(_ birth: Date?) throws -> Bool {
        let allowed = adult(birth)
        var folder = try directory()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var values = URLResourceValues(); values.isExcludedFromBackup = true
        try folder.setResourceValues(values)
        try (allowed ? "adult" : "restricted").write(to: folder.appendingPathComponent("choice"), atomically: true, encoding: .utf8)
        return allowed
    }
}

// MARK: - 正式商品來源
// 每小時由 https://deals.yayalin.com/api/public/products 同步商品、價格與近 30 天走勢。
// 純 GET、不帶任何個人資料；結果快取在本機，離線時沿用上次同步。

struct APIProductList: Decodable {
    let products: [APIProduct]
    let showProductImages: Bool?
}

struct APIProduct: Decodable {
    let id: Int
    let displayName: String?
    let slug: String?
    let affiliateUrl: String?
    let imageUrl: String?
    let category: String?
    let isVisible: Bool?
    let currentPrice: Int?
    let lowestRecordedPrice: Int?
    let highestRecordedPrice: Int?
    let recentHighPrice: Int?
    let discountFrom30dHighPercent: Int?
    let isAtRecordedLow: Bool?
    let historyCount: Int?
    let lastPriceCheckedAt: String?
    let sparkline30d: [APIPricePoint]?
    let adultOnly: Bool?
    let isAdultOnly: Bool?
    let ageRestricted: Bool?
    let minimumAge: Int?
    let minAge: Int?
    let seoTitle: String?
    let seoDescription: String?
    let ageRating: JSONAgeRating?
}

enum JSONAgeRating: Decodable {
    case years(Int), label(String), unknown
    init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if let n = try? c.decode(Int.self) { self = .years(n) }
        else if let s = try? c.decode(String.self) { self = .label(s) }
        else { self = .unknown }
    }
    var restricted: Bool {
        switch self { case let .years(n): return n >= 18; case let .label(s): return (Int(s) ?? 0) >= 18 || LocalCatalogAge.restricted(s); case .unknown: return false }
    }
}

struct APIPricePoint: Decodable {
    let price: Int?
    let recordedAt: String?
}

enum CatalogMapping {
    private static let iso: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()

    static func map(_ api: APIProduct) -> Product? {
        guard let price = api.currentPrice, price > 0 else { return nil }
        let points = (api.sparkline30d ?? []).sorted { ($0.recordedAt ?? "") < ($1.recordedAt ?? "") }
        let history = points.compactMap(\.price).filter { $0 > 0 }
        let events = points.compactMap { point -> PriceEvent? in
            guard let price = point.price, price > 0,
                  let raw = point.recordedAt, let date = iso.date(from: raw) else { return nil }
            return PriceEvent(date: date, price: price)
        }
        let average = history.isEmpty ? price : history.reduce(0, +) / history.count
        return Product(
            id: String(api.id),
            name: api.displayName ?? api.slug ?? "未命名商品",
            category: api.category ?? "其他",
            price: price,
            averagePrice: average,
            lowestPrice: api.lowestRecordedPrice ?? history.min() ?? price,
            highestPrice: api.highestRecordedPrice ?? history.max() ?? price,
            isHistoryLow: api.isAtRecordedLow ?? false,
            isNew: (api.historyCount ?? 99) <= 2,
            isTimeLimited: (api.discountFrom30dHighPercent ?? 0) >= 15,
            priceHistory: history.isEmpty ? [price] : history,
            affiliateURL: api.affiliateUrl.flatMap { URL(string: $0) }.flatMap { $0.scheme == "https" ? $0 : nil },
            imageURL: api.imageUrl.flatMap { URL(string: $0) }.flatMap { $0.scheme == "https" ? $0 : nil },
            pageSlug: api.slug,
            lastPriceCheckedAt: api.lastPriceCheckedAt.flatMap { iso.date(from: $0) },
            ageRestricted: [api.adultOnly,api.isAdultOnly,api.ageRestricted].contains(true) || max(api.minimumAge ?? 0,api.minAge ?? 0) >= 18 || api.ageRating?.restricted == true || LocalCatalogAge.restricted(api.displayName,api.slug,api.category,api.seoTitle,api.seoDescription),
            priceEvents: events
        )
    }
}

@MainActor
final class CatalogStore: ObservableObject {
    enum State: Equatable {
        case idle, loading, ready, failed(String)
    }

    @Published private(set) var products: [Product] = []
    private var allProducts: [Product] = []
    private(set) var allowsRestricted = LocalCatalogAge.choice() == true
    func setAgeVisibility(_ allowed: Bool) {
        allowsRestricted = allowed
        products = allowed ? allProducts : allProducts.filter { $0.ageRestricted != true }
    }
    @Published private(set) var state: State = .idle
    @Published private(set) var lastUpdated: Date?
    @Published private(set) var showProductImages = true

    static let endpoint = URL(string: "https://deals.yayalin.com/api/public/products")!
    static let refreshInterval: TimeInterval = 3600

    private let cacheURL: URL

    init() {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
        cacheURL = (caches ?? URL(fileURLWithPath: NSTemporaryDirectory()))
            .appendingPathComponent("smk-catalog-cache.json")
        loadCache()
    }

    private func loadCache() {
        guard let data = try? Data(contentsOf: cacheURL),
              let decoded = try? JSONDecoder().decode(APIProductList.self, from: data)
        else { return }
        let mapped = decoded.products.filter { $0.isVisible ?? true }.compactMap(CatalogMapping.map)
        allProducts = mapped
        setAgeVisibility(allowsRestricted)
        showProductImages = decoded.showProductImages ?? true
        lastUpdated = mapped.compactMap(\.lastPriceCheckedAt).max()
        if !mapped.isEmpty {
            state = .ready
            PriceAlertStore.shared.evaluate(products: products)
        }
    }

    func loadIfNeeded() async {
        if !allProducts.isEmpty, let lastUpdated,
           Date().timeIntervalSince(lastUpdated) < Self.refreshInterval { return }
        await refresh()
    }

    func refresh() async {
        state = .loading
        do {
            var request = URLRequest(url: Self.endpoint)
            request.timeoutInterval = 20
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                throw URLError(.badServerResponse)
            }
            let decoded = try JSONDecoder().decode(APIProductList.self, from: data)
            let mapped = decoded.products.filter { $0.isVisible ?? true }.compactMap(CatalogMapping.map)
            guard !mapped.isEmpty else { throw URLError(.cannotParseResponse) }
            allProducts = mapped
            setAgeVisibility(allowsRestricted)
            showProductImages = decoded.showProductImages ?? true
            lastUpdated = Date()
            try? data.write(to: cacheURL, options: .atomic)
            state = .ready
            PriceAlertStore.shared.evaluate(products: products)
        } catch {
            // 有快取就沿用，只提示同步失敗；完全沒資料才顯示錯誤頁。
            state = allProducts.isEmpty ? .failed("連不上商品資料，請檢查網路後重試。") : .ready
        }
    }

    func product(id: String) -> Product? { products.first { $0.id == id } }
}

// MARK: - 降價自動通知（本機通知,不用設定）
// 追蹤範圍:購物車裡的商品 + 點開看過的商品。每次同步價格時,只要比上次看到的低就發本機通知。
// 設定頁有一個總開關,關掉就不發(價格紀錄照樣更新,再打開不會補發舊降幅)。
@MainActor
final class PriceAlertStore: ObservableObject {
    static let shared = PriceAlertStore()

    /// 各商品上次同步看到的價格。
    @Published private(set) var lastSeen: [String: Int] = [:]
    /// 商品頁手動開啟「價格變動提醒」的商品:有漲跌都通知(自動追蹤的維持只有降價才通知)。
    @Published private(set) var manualWatches: Set<String> = []
    private let key = "smk.priceDrops.v1"
    private let watchKey = "smk.priceWatches.v1"

    private init() {
        if let data = UserDefaults.standard.data(forKey: key),
           let saved = try? JSONDecoder().decode([String: Int].self, from: data) {
            lastSeen = saved
        }
        if let saved = UserDefaults.standard.array(forKey: watchKey) as? [String] {
            manualWatches = Set(saved)
        }
    }

    func isWatching(_ id: String) -> Bool { manualWatches.contains(id) }

    /// 商品頁的「價格變動提醒」開關。
    func toggleWatch(_ id: String) {
        if manualWatches.contains(id) { manualWatches.remove(id) } else { manualWatches.insert(id) }
        UserDefaults.standard.set(Array(manualWatches), forKey: watchKey)
    }

    /// 追蹤的商品:購物車 + 逛過的(自動) + 商品頁手動開啟的。
    private var watchedIDs: Set<String> {
        var ids = ProductViewLog.allIDs()
        ids.formUnion(manualWatches)
        if let data = UserDefaults.standard.data(forKey: "smk.localData.v1"),
           let local = try? JSONDecoder().decode(LocalData.self, from: data) {
            ids.formUnion(local.cartQuantities.keys)
        }
        return ids
    }

    /// 每次同步到最新價格後呼叫;手動追蹤的有漲跌都通知,自動追蹤的比上次看到的低才通知(第一次看到不發)。
    func clearPendingProductNotices() {
        let center = UNUserNotificationCenter.current()
        let priceID: @Sendable (String) -> Bool = { $0.hasPrefix("smk.priceChange.") || $0.hasPrefix("smk.priceDrop.") }
        center.getPendingNotificationRequests { rows in center.removePendingNotificationRequests(withIdentifiers: rows.map(\.identifier).filter(priceID)) }
        center.getDeliveredNotifications { rows in center.removeDeliveredNotifications(withIdentifiers: rows.map(\.request.identifier).filter(priceID)) }
    }

    func evaluate(products: [Product]) {
        let watched = watchedIDs
        guard !watched.isEmpty else { return }
        let enabled = UserPreferences.load().priceDropNotifications != false
        var changed = false
        for product in products where watched.contains(product.id) {
            if let seen = lastSeen[product.id], product.price != seen, enabled {
                if manualWatches.contains(product.id) {
                    notifyChange(product: product, from: seen)
                } else if product.price < seen {
                    notify(product: product, from: seen)
                }
            }
            if lastSeen[product.id] != product.price {
                lastSeen[product.id] = product.price
                changed = true
            }
        }
        if changed { persist() }
    }

    /// 手動追蹤的商品:價格有變動(漲或跌)就發本機通知。
    private func notifyChange(product: Product, from oldPrice: Int) {
        let dropped = product.price < oldPrice
        let content = UNMutableNotificationContent()
        content.title = dropped ? "關注商品降價了" : "關注商品價格變動"
        content.body = "\(product.name) 從 NT$\(oldPrice.formatted()) \(dropped ? "降到" : "漲到") NT$\(product.price.formatted())。"
        content.sound = .default
        let request = UNNotificationRequest(identifier: "smk.priceChange.\(product.id)",
                                            content: content,
                                            trigger: NotificationTiming.quietHoursTrigger)
        UNUserNotificationCenter.current().add(request)
    }

    private func notify(product: Product, from oldPrice: Int) {
        let content = UNMutableNotificationContent()
        content.title = "追蹤商品降價了"
        content.body = "\(product.name) 從 NT$\(oldPrice.formatted()) 降到 NT$\(product.price.formatted())。"
        content.sound = .default
        let request = UNNotificationRequest(identifier: "smk.priceDrop.\(product.id)",
                                            content: content,
                                            trigger: NotificationTiming.quietHoursTrigger)
        UNUserNotificationCenter.current().add(request)
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(lastSeen) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }
}

// MARK: - 網站好康日曆（與網站 /events 同一個 API）
struct APIEventList: Decodable { let events: [APIEvent]? }

struct APIEvent: Decodable {
    let badge: String?
    let eventDate: String?
    let title: String?
    let summary: String?
    let content: String?
    let adultOnly: Bool?
    let isAdultOnly: Bool?
    let ageRestricted: Bool?
    let minimumAge: Int?
    let minAge: Int?
    let ageRating: JSONAgeRating?
}

struct SiteEvent: Identifiable, Hashable {
    let id: String
    var badge: String
    var dateText: String
    var title: String
    var summary: String
    var content: String
    var date: Date?
    var ageRestricted = false
}

enum EventMapping {
    static func map(_ api: APIEvent) -> SiteEvent? {
        guard let title = api.title?.trimmingCharacters(in: .whitespacesAndNewlines), !title.isEmpty else { return nil }
        let dateText = api.eventDate?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return SiteEvent(id: title + "|" + dateText,
                         badge: api.badge ?? "活動情報",
                         dateText: dateText,
                         title: title,
                         summary: api.summary ?? "",
                         content: api.content ?? "",
                         date: parse(dateText),
                         ageRestricted: [api.adultOnly, api.isAdultOnly, api.ageRestricted].contains(true) || max(api.minimumAge ?? 0, api.minAge ?? 0) >= 18 || api.ageRating?.restricted == true || LocalCatalogAge.restricted(title, api.badge, api.summary, api.content))
    }

    /// 接受 2026-12-20、2026/12/20、2026.12.20、2026年12月20日、12/20、12月20日 等寫法。
    static func parse(_ text: String) -> Date? {
        let trimmed = String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(24))
        guard !trimmed.isEmpty else { return nil }
        let calendar = Calendar.current
        for format in ["yyyy-MM-dd", "yyyy/MM/dd", "yyyy.MM.dd", "yyyy年M月d日"] {
            let formatter = DateFormatter()
            formatter.calendar = calendar
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.dateFormat = format
            if let date = formatter.date(from: trimmed) { return date }
        }
        for format in ["M/d", "MM/dd", "M月d日"] {
            let formatter = DateFormatter()
            formatter.calendar = calendar
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.dateFormat = format
            if let date = formatter.date(from: trimmed) {
                var comps = calendar.dateComponents([.month, .day], from: date)
                comps.year = calendar.component(.year, from: Date())
                return calendar.date(from: comps)
            }
        }
        return nil
    }
}

@MainActor
final class EventStore: ObservableObject {
    enum State: Equatable { case idle, loading, ready, failed }

    @Published private(set) var events: [SiteEvent] = []
    private var allEvents: [SiteEvent] = []
    private(set) var allowsRestricted = LocalCatalogAge.choice() == true
    func setAgeVisibility(_ allowed: Bool) {
        allowsRestricted = allowed
        events = allowed ? allEvents : allEvents.filter { !$0.ageRestricted }
    }
    @Published private(set) var state: State = .idle

    static let endpoint = URL(string: "https://deals.yayalin.com/api/public/events")!
    static let refreshInterval: TimeInterval = 3600
    private let cacheURL: URL
    private var lastFetch: Date?

    init() {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        cacheURL = caches.appendingPathComponent("smk-events-cache.json")
        if let data = try? Data(contentsOf: cacheURL),
           let decoded = try? JSONDecoder().decode(APIEventList.self, from: data) {
            allEvents = (decoded.events ?? []).compactMap(EventMapping.map)
            setAgeVisibility(allowsRestricted)
            if !allEvents.isEmpty { state = .ready }
        }
    }

    func loadIfNeeded() async {
        if let lastFetch, Date().timeIntervalSince(lastFetch) < Self.refreshInterval { return }
        await refresh()
    }

    func refresh() async {
        state = .loading
        do {
            var request = URLRequest(url: Self.endpoint)
            request.timeoutInterval = 15
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                throw URLError(.badServerResponse)
            }
            let decoded = try JSONDecoder().decode(APIEventList.self, from: data)
            allEvents = (decoded.events ?? []).compactMap(EventMapping.map)
            setAgeVisibility(allowsRestricted)
            try? data.write(to: cacheURL, options: .atomic)
            lastFetch = Date()
            state = .ready
        } catch {
            state = allEvents.isEmpty ? .failed : .ready
        }
    }
}
