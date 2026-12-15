import Foundation
import Combine

enum ExpenseCategory: String, Codable, CaseIterable, Identifiable {
    case breakfast = "早餐", drinks = "飲料", food = "其他飲食"
    case transit = "車資", supplies = "日用品", other = "其他"

    var id: String { rawValue }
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

/// 分享內容只含公開商品欄位：名稱、分類、目前價格。
/// 不含購買連結、帳本、載具或任何個人資料。
struct DealShare {
    let name: String
    let category: String
    let price: Int

    init(product: Product) {
        name = product.name
        category = product.category
        price = product.price
    }

    var text: String {
        "省錢屁孩日記｜好康分享\n\(name)\n分類：\(category)\n目前價格：NT$\(price.formatted())（以酷澎頁面為準）\n這則分享不含購買連結。"
    }
}
