import Foundation
import Combine
import UserNotifications

enum ExpenseCategory: String, Codable, CaseIterable, Identifiable, Sendable {
    // 既有 case 的 rawValue 不可改動,舊紀錄靠它解碼。
    case breakfast = "早餐", lunch = "午餐", dinner = "晚餐"
    case drinks = "飲料", snack = "點心", food = "其他飲食"
    case transit = "車資", travel = "旅遊", telecom = "通訊"
    case shopping = "購物", supplies = "日用品", home = "居家"
    case entertainment = "娛樂", medical = "醫療", education = "教育"
    case social = "人情", investment = "投資", other = "其他"

    var id: String { rawValue }

    /// 手勢記帳圓形選單的細分選項。
    static let subcategories: [ExpenseCategory: [String]] = [
        .breakfast: ["早餐店", "超商", "麵包店"],
        .lunch: ["便當", "小吃", "餐廳", "外送"],
        .dinner: ["便當", "小吃", "餐廳", "外送"],
        .drinks: ["咖啡", "手搖飲", "超商飲料"],
        .snack: ["甜點", "零食", "鹹食"],
        .food: ["水果", "宵夜", "聚餐"],
        .transit: ["捷運", "公車", "計程車", "加油", "停車"],
        .travel: ["住宿", "交通", "門票", "餐飲"],
        .telecom: ["電信費", "網路費"],
        .shopping: ["服飾", "3C", "美妝", "生活雜貨"],
        .supplies: ["衛生紙品", "清潔用品", "文具"],
        .home: ["房租", "水電", "家具", "修繕"],
        .entertainment: ["電影", "遊戲", "串流", "KTV"],
        .medical: ["門診", "藥品", "保健品"],
        .education: ["書籍", "課程", "學費"],
        .social: ["紅包", "禮物", "請客"],
        .investment: ["股票", "基金", "其他"],
        .other: ["其他"]
    ]

    var icon: String {
        switch self {
        case .breakfast, .lunch, .dinner: return "fork.knife"
        case .drinks: return "cup.and.saucer"
        case .snack, .food: return "birthday.cake"
        case .transit: return "bus"
        case .travel: return "airplane"
        case .telecom: return "iphone"
        case .shopping: return "bag"
        case .supplies, .home: return "house"
        case .entertainment: return "gamecontroller"
        case .medical: return "cross.case"
        case .education: return "book"
        case .social: return "gift"
        case .investment: return "chart.line.uptrend.xyaxis"
        case .other: return "ellipsis.circle"
        }
    }
}

struct Expense: Identifiable, Codable, Sendable {
    var id = UUID()
    var amount: Int
    var category: ExpenseCategory
    /// 子分類（圓形選單選的細項），舊紀錄沒有這個值。
    var subcategory: String? = nil
    var note: String
    var date = Date()
    /// Only for confirmed paper invoice imports; omitted from older ledger entries.
    var paperReceiptKey: String? = nil

    static func validAmount(_ text: String) -> Int? {
        guard !text.isEmpty, text.count <= 9,
              text.allSatisfy({ $0.isASCII && $0.isNumber }),
              let value = Int(text), value > 0 else { return nil }
        return value
    }
}

struct CartRow: Identifiable {
    let product: Product
    let quantity: Int
    var id: String { product.id }
    var subtotal: Int { product.price * quantity }
}

struct LocalData: Codable, Sendable {
    var expenses: [Expense] = []
    var cartQuantities: [String: Int] = [:]

    func expenses(inMonthOf month: Date, calendar: Calendar = .current) -> [Expense] {
        expenses.filter { calendar.isDate($0.date, equalTo: month, toGranularity: .month) }
            .sorted { $0.date > $1.date }
    }

    static let maxQuantity = 99

    func cartRows(in products: [Product]) -> [CartRow] {
        products.compactMap { product in
            guard let quantity = cartQuantities[product.id], quantity > 0 else { return nil }
            return CartRow(product: product, quantity: min(quantity, Self.maxQuantity))
        }
    }

    mutating func setQuantity(_ value: Int, for id: String) {
        cartQuantities[id] = value > 0 ? min(value, Self.maxQuantity) : nil
    }
}

@MainActor
final class LocalStore: ObservableObject {
    @Published private(set) var data = LocalData()
    @Published private(set) var storageProblem: String?
    @Published private(set) var readState = LedgerReadState.loading
    private let defaults: UserDefaults
    private let key = "smk.localData.v1"
    private var started = false

    /// Foundation documents UserDefaults as thread-safe. This wrapper is read-only, and boot gates
    /// every app write until the snapshot has been decoded on a background task.
    private struct BootSource: @unchecked Sendable {
        let defaults: UserDefaults
        let key: String
        func read() -> LocalData? {
            LedgerSnapshotDecoder.decode(defaults.object(forKey: key), empty: { LocalData() })
        }
    }

    init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    /// No minimum spinner duration. A completed read transitions immediately; failure retains bytes.
    func loadIfNeeded() async {
        guard !started else { return }
        started = true
        let input = BootSource(defaults: defaults, key: key)
        let snapshot = await Task.detached(priority: .userInitiated) { input.read() }.value
        if let snapshot {
            data = snapshot
            readState = .ready
        } else {
            storageProblem = "無法讀取已儲存的資料，暫停寫入以保留原資料。"
            readState = .unreadable
        }
    }

    @discardableResult
    func save(_ expense: Expense) -> Bool {
        guard Expense.validAmount(String(expense.amount)) != nil,
              expense.note.count <= 120 else { return false }
        var next = data
        if let index = next.expenses.firstIndex(where: { $0.id == expense.id }) {
            next.expenses[index] = expense
        } else {
            next.expenses.append(expense)
        }
        return commit(next)
    }

    enum ReceiptSaveResult { case saved, duplicate, invalid, unavailable }

    func savePaperReceipt(key receiptKey: String, total: Int, entries: [Expense]) -> ReceiptSaveResult {
        guard readState.allowsWrites else { return .unavailable }
        let ids = Set(entries.map(\.id))
        guard ids.count == entries.count, !data.expenses.contains(where: { ids.contains($0.id) }),
              entries.allSatisfy({ $0.paperReceiptKey == receiptKey && $0.note.count <= 120 }) else { return .invalid }
        switch ReceiptPosting.check(key: receiptKey, total: total, amounts: entries.map(\.amount),
                                    existingKeys: data.expenses.compactMap(\.paperReceiptKey)) {
        case .invalid: return .invalid
        case .duplicate: return .duplicate
        case .valid: break
        }
        var next = data
        next.expenses.append(contentsOf: entries)
        return commit(next) ? .saved : .unavailable
    }

    func removeExpense(_ id: UUID) {
        var next = data
        next.expenses.removeAll { $0.id == id }
        commit(next)
    }

    func quantity(for id: String) -> Int {
        min(LocalData.maxQuantity, max(0, data.cartQuantities[id, default: 0]))
    }

    @discardableResult
    func setQuantity(_ quantity: Int, for id: String) -> Bool {
        var next = data
        next.setQuantity(quantity, for: id)
        return commit(next)
    }

    @discardableResult
    private func commit(_ next: LocalData) -> Bool {
        guard readState.allowsWrites else { return false }
        guard let encoded = try? JSONEncoder().encode(next) else {
            storageProblem = "這次沒有存成功，請再試一次。"
            return false
        }
        defaults.set(encoded, forKey: key)
        data = next
        storageProblem = nil
        return true
    }
}

// MARK: - App 使用活動紀錄(本機):推估她平常的活躍時段,通知避開不活躍時間
enum ActivityLog {
    private static let key = "smk.activityLog.v1"
    private static let maxEntries = 600

    /// App 進到前景時記一筆時間;只存本機,不外流。
    static func recordOpen() {
        var log = UserDefaults.standard.array(forKey: key) as? [Double] ?? []
        log.append(Date().timeIntervalSince1970)
        if log.count > maxEntries { log = Array(log.suffix(maxEntries)) }
        UserDefaults.standard.set(log, forKey: key)
    }

    static func load() -> [Date] {
        (UserDefaults.standard.array(forKey: key) as? [Double] ?? []).map { Date(timeIntervalSince1970: $0) }
    }
}

// MARK: - 通知時機:看 App 打開與記帳的整點分布,挑她平常活躍的時段送
enum NotificationTiming {
    /// 最活躍的整點(App 打開次數權重同記帳);紀錄太少又落在半夜時,退回晚上 9 點。
    static func activeHour(expenses: [Expense]) -> Int {
        let cal = Calendar.current
        var counts: [Int: Int] = [:]
        for date in ActivityLog.load() { counts[cal.component(.hour, from: date), default: 0] += 1 }
        for entry in expenses { counts[cal.component(.hour, from: entry.date), default: 0] += 1 }
        let best = counts.max { $0.value < $1.value }?.key ?? 21
        if (0...6).contains(best), (counts[best] ?? 0) < 3 { return 21 }
        return best
    }

    /// 半夜(0–7 點)同步到價格時,延到她活躍的整點再發;其他時段回 nil = 立刻發。
    static var quietHoursTrigger: UNCalendarNotificationTrigger? {
        let hour = Calendar.current.component(.hour, from: .now)
        guard (0...6).contains(hour) else { return nil }
        var components = DateComponents()
        components.hour = activeHour(expenses: [])
        components.minute = 5
        return UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
    }
}

// MARK: - 商品瀏覽紀錄(本機):回顧的「最常逛的商品」用,只存次數不外流
enum ProductViewLog {
    private static let key = "smk.productViews.v1"

    static func record(_ productID: String) {
        var counts = UserDefaults.standard.dictionary(forKey: key) as? [String: Int] ?? [:]
        counts[productID, default: 0] += 1
        UserDefaults.standard.set(counts, forKey: key)
    }

    static func allIDs() -> Set<String> {
        Set((UserDefaults.standard.dictionary(forKey: key) as? [String: Int] ?? [:]).keys)
    }

    /// (總點開次數, 逛過幾件不同商品)
    static func stats() -> (opens: Int, distinct: Int) {
        let counts = UserDefaults.standard.dictionary(forKey: key) as? [String: Int] ?? [:]
        return (counts.values.reduce(0, +), counts.count)
    }

    /// 看過最多次的前幾名商品(還在商品庫裡的才列)。
    static func top(_ limit: Int, in products: [Product]) -> [(product: Product, count: Int)] {
        let counts = UserDefaults.standard.dictionary(forKey: key) as? [String: Int] ?? [:]
        return counts.filter { $0.value > 0 }
            .sorted { $0.value > $1.value }
            .compactMap { id, count in products.first { $0.id == id }.map { (product: $0, count: count) } }
            .prefix(limit).map { $0 }
    }
}

// MARK: - 優惠檔期瀏覽紀錄(本機):回顧的「關注的優惠」用
enum EventViewLog {
    private static let key = "smk.eventViews.v1"

    static func record(_ event: SiteEvent) {
        var titles = UserDefaults.standard.dictionary(forKey: key) as? [String: String] ?? [:]
        titles[event.id] = event.title
        UserDefaults.standard.set(titles, forKey: key)
    }

    /// (看過幾個檔期, 最近看的一個標題)
    static func stats() -> (count: Int, latestTitle: String?) {
        let titles = UserDefaults.standard.dictionary(forKey: key) as? [String: String] ?? [:]
        return (titles.count, titles.values.sorted().last)
    }
}
