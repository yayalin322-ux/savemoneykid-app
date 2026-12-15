import Foundation
import Combine

enum ExpenseCategory: String, Codable, CaseIterable, Identifiable {
    // 既有 case 的 rawValue 不可改動,舊紀錄靠它解碼。
    case breakfast = "早餐", lunch = "午餐", dinner = "晚餐"
    case drinks = "飲料", snack = "點心", food = "其他飲食"
    case transit = "車資", travel = "旅遊", telecom = "通訊"
    case shopping = "購物", supplies = "日用品", home = "居家"
    case entertainment = "娛樂", medical = "醫療", education = "教育"
    case social = "人情", investment = "投資", other = "其他"

    var id: String { rawValue }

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

struct Expense: Identifiable, Codable {
    var id = UUID()
    var amount: Int
    var category: ExpenseCategory
    var note: String
    var date = Date()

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

struct LocalData: Codable {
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
    @Published private(set) var data: LocalData
    @Published private(set) var storageProblem: String?
    private let defaults: UserDefaults
    private let key = "smk.localData.v1"
    private var canWrite = true

    /// Device-local app storage. No network calls or account integration.
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let saved = defaults.data(forKey: key) {
            do { data = try JSONDecoder().decode(LocalData.self, from: saved) }
            catch {
                data = LocalData()
                canWrite = false
                storageProblem = "無法讀取已儲存的資料，暫停寫入以保留原資料。"
            }
        } else {
            data = LocalData()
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

    func removeExpense(_ id: UUID) {
        var next = data
        next.expenses.removeAll { $0.id == id }
        commit(next)
    }

    func quantity(for id: String) -> Int {
        min(LocalData.maxQuantity, max(0, data.cartQuantities[id, default: 0]))
    }

    func setQuantity(_ quantity: Int, for id: String) {
        var next = data
        next.setQuantity(quantity, for: id)
        commit(next)
    }

    @discardableResult
    private func commit(_ next: LocalData) -> Bool {
        guard canWrite else { return false }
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
