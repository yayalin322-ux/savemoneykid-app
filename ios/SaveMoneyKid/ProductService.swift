import Foundation
import UserNotifications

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
        products = mapped
        showProductImages = decoded.showProductImages ?? true
        lastUpdated = mapped.compactMap(\.lastPriceCheckedAt).max()
        if !mapped.isEmpty {
            state = .ready
            PriceAlertStore.shared.evaluate(products: mapped)
        }
    }

    func loadIfNeeded() async {
        if !products.isEmpty, let lastUpdated,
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
            products = mapped
            showProductImages = decoded.showProductImages ?? true
            lastUpdated = Date()
            try? data.write(to: cacheURL, options: .atomic)
            state = .ready
            PriceAlertStore.shared.evaluate(products: mapped)
        } catch {
            // 有快取就沿用，只提示同步失敗；完全沒資料才顯示錯誤頁。
            state = products.isEmpty ? .failed("連不上商品資料，請檢查網路後重試。") : .ready
        }
    }

    func product(id: String) -> Product? { products.first { $0.id == id } }
}

// MARK: - 到價提醒（本機通知）
@MainActor
final class PriceAlertStore: ObservableObject {
    struct Alert: Codable, Equatable {
        /// 目標價;0 表示只看降價、不設目標。
        var target: Int
        var lastNotifiedPrice: Int?
        /// 有降價就通知(不用等到目標價)。
        var watchDrop: Bool?
        /// 上次同步看到的價格,降價通知用。
        var lastSeenPrice: Int?
    }

    static let shared = PriceAlertStore()

    @Published private(set) var alerts: [String: Alert] = [:]
    private let key = "smk.priceAlerts.v1"

    private init() {
        if let data = UserDefaults.standard.data(forKey: key),
           let saved = try? JSONDecoder().decode([String: Alert].self, from: data) {
            alerts = saved
        }
    }

    func target(for productID: String) -> Int? {
        guard let target = alerts[productID]?.target, target > 0 else { return nil }
        return target
    }

    func watchingDrop(for productID: String) -> Bool { alerts[productID]?.watchDrop == true }

    func set(productID: String, target: Int) {
        let existing = alerts[productID]
        alerts[productID] = Alert(target: target, lastNotifiedPrice: existing?.lastNotifiedPrice,
                                  watchDrop: existing?.watchDrop, lastSeenPrice: existing?.lastSeenPrice)
        persist()
        // 第一次儲存時才會向使用者請求通知權限。
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    /// 開關「有降價就通知」;從未設目標價的商品會建一筆 target=0(不做到價判斷)的提醒。
    func setWatchDrop(productID: String, on: Bool) {
        if var existing = alerts[productID] {
            existing.watchDrop = on
            if !on && existing.target == 0 {
                alerts[productID] = nil
            } else {
                alerts[productID] = existing
            }
        } else if on {
            alerts[productID] = Alert(target: 0, watchDrop: true)
        }
        persist()
        if on {
            UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
        }
    }

    func remove(productID: String) {
        alerts[productID] = nil
        persist()
    }

    /// 每次同步到最新價格後呼叫；價格低於目標且尚未對此價格通知過，就發本機通知。
    func evaluate(products: [Product]) {
        var changed = false
        for product in products {
            guard var alert = alerts[product.id] else { continue }
            // 降價通知:比上次同步看到的價格低才推,第一次看到不推。
            if alert.watchDrop == true, let seen = alert.lastSeenPrice, product.price < seen {
                notifyDrop(product: product, from: seen)
            }
            alert.lastSeenPrice = product.price
            if alert.target > 0, product.price <= alert.target,
               alert.lastNotifiedPrice != product.price {
                notify(product: product, target: alert.target)
                alert.lastNotifiedPrice = product.price
            }
            alerts[product.id] = alert
            changed = true
        }
        if changed { persist() }
    }

    private func notifyDrop(product: Product, from oldPrice: Int) {
        let content = UNMutableNotificationContent()
        content.title = "追蹤商品降價了"
        content.body = "\(product.name) 從 NT$\(oldPrice.formatted()) 降到 NT$\(product.price.formatted())。"
        content.sound = .default
        let request = UNNotificationRequest(identifier: "smk.priceDrop.\(product.id)",
                                            content: content,
                                            trigger: NotificationTiming.quietHoursTrigger)
        UNUserNotificationCenter.current().add(request)
    }

    private func notify(product: Product, target: Int) {
        let content = UNMutableNotificationContent()
        content.title = "到價提醒"
        content.body = "\(product.name) 現在 NT$\(product.price.formatted())，已低於你的目標 NT$\(target.formatted())。"
        content.sound = .default
        let request = UNNotificationRequest(identifier: "smk.priceAlert.\(product.id)",
                                            content: content,
                                            trigger: NotificationTiming.quietHoursTrigger)
        UNUserNotificationCenter.current().add(request)
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(alerts) {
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
}

struct SiteEvent: Identifiable, Hashable {
    let id: String
    var badge: String
    var dateText: String
    var title: String
    var summary: String
    var content: String
    var date: Date?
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
                         date: parse(dateText))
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
            events = (decoded.events ?? []).compactMap(EventMapping.map)
            if !events.isEmpty { state = .ready }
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
            events = (decoded.events ?? []).compactMap(EventMapping.map)
            try? data.write(to: cacheURL, options: .atomic)
            lastFetch = Date()
            state = .ready
        } catch {
            state = events.isEmpty ? .failed : .ready
        }
    }
}
