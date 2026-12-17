import Foundation

/// Taiwan MOF printed e-invoice proof, domestic format only. No network or stored raw scans.
struct ReceiptQR: Equatable {
    struct Item: Equatable {
        let name: String
        let amount: Int
    }
    enum ParseError: Error { case notDomesticInvoice, missingPair }

    struct FrameCode {
        let payload: String
        let bounds: CGRect // Vision-normalized, origin bottom-left
    }

    /// Must be called with observations from one image only. Never merge two frames.
    static func parseCapture(_ observations: [FrameCode]) throws -> Self {
        let left = observations.filter { (try? parse(left: $0.payload)) != nil }
        let right = observations.filter { isRight($0.payload) }
        guard left.count == 1, right.count == 1, let first = left.first, let second = right.first else {
            throw ParseError.missingPair
        }
        let a = first.bounds, b = second.bounds
        let size = max(a.width, b.width, a.height, b.height)
        guard size.isFinite, size > 0, a.midX < b.midX,
              abs(a.midY - b.midY) <= size * 0.8,
              b.midX - a.midX <= size * 4 else { throw ParseError.missingPair }
        return try parse(left: first.payload, right: second.payload)
    }

    let number: String
    let date: Date
    let seller: String
    let total: Int
    let encodedCount: Int
    let transactionCount: Int
    let items: [Item]
    let itemsAreComplete: Bool

    var ledgerKey: String { "\(number):\(Int(date.timeIntervalSince1970)):\(seller)" }

    // Camera frameworks deliver a Unicode string. Reject lossy replacement characters instead of
    // fabricating an item name. Right has no invoice ID; capture both from the same paper.
    static func parse(left: String, right: String? = nil) throws -> Self {
        guard left.utf8.count <= 8192, right.map({ $0.utf8.count <= 8192 && isRight($0) }) ?? true,
              left.utf8.count >= 77 else { throw ParseError.notDomesticInvoice }
        let bytes = Array(left.utf8)
        guard bytes.prefix(77).allSatisfy({ $0 < 128 }) else { throw ParseError.notDomesticInvoice }
        func field(_ start: Int, _ end: Int) -> String { String(decoding: bytes[start..<end], as: UTF8.self) }
        let number = field(0, 10), rocDate = field(10, 17), random = field(17, 21)
        let buyer = field(37, 45)
        guard number.prefix(2).utf8.allSatisfy({ (65...90).contains($0) }),
              digits(String(number.suffix(8))), digits(random), digits(buyer),
              hex(field(21, 29)), hex(field(29, 37)), let date = taiwanDate(rocDate),
              let total = Int(field(29, 37), radix: 16) else {
            throw ParseError.notDomesticInvoice
        }
        // Correct fixed boundaries: sales 21..<29, total 29..<37, buyer 37..<45, seller 45..<53.
        let sellerID = field(45, 53)
        guard digits(sellerID), sellerID != "00000000",
              total > 0, total <= 999_999_999,
              let verification = Data(base64Encoded: field(53, 77)), verification.count == 16 else {
            throw ParseError.notDomesticInvoice
        }
        let tail = String(decoding: bytes.dropFirst(77), as: UTF8.self)
        let parts = tail.split(separator: ":", maxSplits: 5, omittingEmptySubsequences: false)
        guard parts.count == 6, parts[0].isEmpty, parts[1].utf8.count == 10,
              digits(String(parts[2])), digits(String(parts[3])),
              let coded = Int(parts[2]), let count = Int(parts[3]), (0...999).contains(count),
              (0...count).contains(coded), ["0", "1", "2"].contains(parts[4]) else {
            // Not a supported domestic proof. In particular don't treat a foreign invoice's
            // fixed header as a TWD total without identifying its extension.
            throw ParseError.notDomesticInvoice
        }
        let layout = String(parts[5]) + (right.map { String($0.dropFirst(2)) } ?? "")
        let decoded: String?
        if parts[4] == "2" {
            decoded = Data(base64Encoded: layout).flatMap { String(data: $0, encoding: .utf8) }
        } else { decoded = layout }
        var items: [Item] = []
        var validRows = 0
        if let decoded {
            let fields = decoded.split(separator: ":", omittingEmptySubsequences: false)
            for row in 0..<coded {
                let offset = row * 3
                guard offset + 2 < fields.count else { break }
                let name = fields[offset].trimmingCharacters(in: .whitespacesAndNewlines)
                guard !name.isEmpty, !name.contains("�"),
                      let qty = decimal(fields[offset + 1]), qty > 0,
                      let unit = decimal(fields[offset + 2]), unit > 0,
                      let amount = wholeAmount(qty * unit) else { break }
                validRows += 1
                items.append(Item(name: name, amount: amount))
            }
        }
        let sum = items.reduce(Int64(0)) { $0 + Int64($1.amount) }
        return Self(number: number, date: date, seller: sellerID, total: total, encodedCount: coded,
                    transactionCount: count, items: items,
                    itemsAreComplete: coded > 0 && coded == count && validRows == count && sum == Int64(total))
    }

    static func isRight(_ raw: String) -> Bool { raw.hasPrefix("**") }

    private static func digits(_ value: String) -> Bool {
        !value.isEmpty && value.utf8.allSatisfy { (48...57).contains($0) }
    }

    private static func hex(_ value: String) -> Bool {
        value.utf8.allSatisfy { (48...57).contains($0) || (65...70).contains($0) || (97...102).contains($0) }
    }

    private static func taiwanDate(_ raw: String) -> Date? {
        guard raw.count == 7, digits(raw), let roc = Int(raw.prefix(3)), (1...300).contains(roc),
              let month = Int(raw.dropFirst(3).prefix(2)), let day = Int(raw.suffix(2)),
              (1...12).contains(month), (1...31).contains(day) else { return nil }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Taipei") ?? TimeZone(secondsFromGMT: 8 * 3600)!
        let year = roc + 1911
        guard let date = cal.date(from: DateComponents(year: year, month: month, day: day, hour: 12)),
              cal.component(.day, from: date) == day, cal.component(.month, from: date) == month else { return nil }
        return date
    }

    private static func decimal(_ field: Substring) -> Decimal? {
        guard !field.isEmpty, field.count <= 15,
              field.utf8.allSatisfy({ (48...57).contains($0) || $0 == 46 }),
              field.filter({ $0 == "." }).count <= 1 else { return nil }
        return Decimal(string: String(field), locale: Locale(identifier: "en_US_POSIX"))
    }

    private static func wholeAmount(_ value: Decimal) -> Int? {
        guard value > 0, value <= 999_999_999 else { return nil }
        var input = value, rounded = Decimal()
        NSDecimalRound(&rounded, &input, 0, .plain)
        return rounded == value ? NSDecimalNumber(decimal: value).intValue : nil
    }
}

/// Rules return storage-neutral IDs. Overlapping signals deliberately require confirmation.
enum ReceiptCategoryRule: String, CaseIterable {
    case drinks, snack, food, supplies, transit
    private var terms: [String] {
        switch self {
        case .drinks: return ["咖啡", "奶茶", "紅茶", "綠茶", "果汁", "牛奶", "豆漿", "礦泉水"]
        case .snack: return ["餅乾", "洋芋片", "巧克力", "冰淇淋"]
        case .food: return ["便當", "飯糰", "泡麵", "水餃"]
        case .supplies: return ["衛生紙", "洗衣精", "洗碗精", "垃圾袋", "牙膏", "乾電池"]
        case .transit: return ["停車費", "汽油", "捷運車票"]
        }
    }
    static func suggest(_ name: String) -> Self? {
        let normalized = name.filter { !$0.isWhitespace }
        let matches = allCases.filter { group in group.terms.contains { normalized.contains($0) } }
        return matches.count == 1 ? matches[0] : nil
    }
}

/// Shared by the review screen and local ledger transaction. Whole-receipt and item
/// amounts are alternatives, never appended to one another.
enum ReceiptPosting {
    enum Check: Equatable { case valid, duplicate, invalid }

    static func amounts(for receipt: ReceiptQR, byItems: Bool) -> [Int]? {
        if !byItems { return [receipt.total] }
        return receipt.itemsAreComplete ? receipt.items.map(\.amount) : nil
    }

    static func check(key: String, total: Int, amounts: [Int], existingKeys: [String]) -> Check {
        guard !key.isEmpty, (1...999_999_999).contains(total), !amounts.isEmpty, amounts.count <= 999,
              amounts.allSatisfy({ (1...999_999_999).contains($0) }),
              amounts.reduce(Int64(0), { $0 + Int64($1) }) == Int64(total) else { return .invalid }
        return existingKeys.contains(key) ? .duplicate : .valid
    }
}
