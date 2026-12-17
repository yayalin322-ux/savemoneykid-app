import Foundation
import XCTest
@testable import ReceiptCore

private struct Fixture: Decodable { let left: String; let right: String }
private let examples = try! JSONDecoder().decode([Fixture].self, from: Data(contentsOf: Bundle.module.url(forResource: "mof-qr-examples", withExtension: "json")!))

final class ReceiptQRTests: XCTestCase {
    func testAllThreeOfficialFormats() throws {
        let expected = [ReceiptQR.Item(name: "乾電池", amount: 105), .init(name: "口罩", amount: 210), .init(name: "牛奶", amount: 25)]
        for fixture in examples {
            let result = try ReceiptQR.parse(left: fixture.left, right: fixture.right)
            XCTAssertEqual(result.number, "AB11223344")
            XCTAssertEqual(result.seller, "01234567")
            XCTAssertEqual(result.date.timeIntervalSince1970, 1_369_281_600)
            XCTAssertEqual(result.total, 340)
            XCTAssertEqual(result.encodedCount, 3)
            XCTAssertEqual(result.transactionCount, 3)
            XCTAssertEqual(result.items, expected)
            XCTAssertTrue(result.itemsAreComplete)
        }
    }

    func testCameraRequiresOneValidPairFromOneFrame() throws {
        let example = examples[1]
        let left = ReceiptQR.FrameCode(payload: example.left, bounds: CGRect(x: 0.22, y: 0.4, width: 0.1, height: 0.1))
        let right = ReceiptQR.FrameCode(payload: example.right, bounds: CGRect(x: 0.46, y: 0.41, width: 0.1, height: 0.1))
        // Two separate frames, each containing one valid half, never combine.
        XCTAssertThrowsError(try ReceiptQR.parseCapture([left]))
        XCTAssertThrowsError(try ReceiptQR.parseCapture([right]))
        XCTAssertThrowsError(try ReceiptQR.parseCapture([left, right, right]))
        let reversed = ReceiptQR.FrameCode(payload: example.right, bounds: CGRect(x: 0.02, y: 0.4, width: 0.1, height: 0.1))
        XCTAssertThrowsError(try ReceiptQR.parseCapture([left, reversed]))
        let differentRow = ReceiptQR.FrameCode(payload: example.right, bounds: CGRect(x: 0.44, y: 0.68, width: 0.1, height: 0.1))
        XCTAssertThrowsError(try ReceiptQR.parseCapture([left, differentRow]))
        let combined = try ReceiptQR.parseCapture([right, left])
        XCTAssertTrue(combined.itemsAreComplete)
        XCTAssertEqual(combined.total, 340)
        let truncated = ReceiptQR.FrameCode(payload: "**", bounds: right.bounds)
        let partial = try ReceiptQR.parseCapture([left, truncated])
        XCTAssertFalse(partial.itemsAreComplete)
        XCTAssertNil(ReceiptPosting.amounts(for: partial, byItems: true))
    }

    func testPartialQrCannotBecomeItemEntries() throws {
        let example = examples[1]
        let onlyLeft = try ReceiptQR.parse(left: example.left)
        XCTAssertEqual(onlyLeft.items.count, 1)
        XCTAssertEqual(onlyLeft.total, 340)
        XCTAssertFalse(onlyLeft.itemsAreComplete)
        for (left, right) in [
            (example.left.replacingOccurrences(of: ":3:3:", with: ":3:4:"), example.right),
            (example.left, example.right.replacingOccurrences(of: ":210:", with: ":211:")),
            (example.left, example.right.replacingOccurrences(of: ":210:", with: ":0:")),
            (example.left, example.right.replacingOccurrences(of: "口罩", with: "�罩")),
            (examples[2].left, "**not base64")
        ] { XCTAssertFalse(try ReceiptQR.parse(left: left, right: right).itemsAreComplete) }
    }

    func testRejectsOtherBarcodesAndInvalidHeaders() {
        let left = examples[1].left
        for bad in ["/ABCDEFG", "https://example.invalid", examples[1].right, String(left.prefix(76)),
                    left.replacingOccurrences(of: "1020523", with: "1020230"),
                    left.replacingOccurrences(of: ":3:3:1:", with: ":3:3:3:"),
                    left.replacingOccurrences(of: ":3:3:1:", with: ":4:3:1:")] {
            XCTAssertThrowsError(try ReceiptQR.parse(left: bad))
        }
        XCTAssertThrowsError(try ReceiptQR.parse(left: left, right: "not a right code"))
    }

    func testDuplicateIdentityDoesNotDependOnScanMode() throws {
        let example = examples[0]
        let first = try ReceiptQR.parse(left: example.left)
        let second = try ReceiptQR.parse(left: example.left, right: example.right)
        XCTAssertEqual(first.ledgerKey, second.ledgerKey)
        XCTAssertFalse(first.itemsAreComplete)
        XCTAssertTrue(second.itemsAreComplete)
    }

    func testPostingAllowsOneBalancedModeAndRejectsDuplicate() throws {
        let example = examples[1]
        let receipt = try ReceiptQR.parse(left: example.left, right: example.right)
        let lines = try XCTUnwrap(ReceiptPosting.amounts(for: receipt, byItems: true))
        let whole = try XCTUnwrap(ReceiptPosting.amounts(for: receipt, byItems: false))
        XCTAssertEqual(lines, [105, 210, 25])
        XCTAssertEqual(whole, [340])
        for amounts in [lines, whole] {
            XCTAssertEqual(ReceiptPosting.check(key: receipt.ledgerKey, total: receipt.total,
                amounts: amounts, existingKeys: []), .valid)
            XCTAssertEqual(ReceiptPosting.check(key: receipt.ledgerKey, total: receipt.total,
                amounts: amounts, existingKeys: [receipt.ledgerKey]), .duplicate)
        }
        for amounts in [lines + whole, [105], [], [340, 0]] {
            XCTAssertEqual(ReceiptPosting.check(key: receipt.ledgerKey, total: receipt.total,
                amounts: amounts, existingKeys: []), .invalid)
        }
        let partial = try ReceiptQR.parse(left: example.left)
        XCTAssertNil(ReceiptPosting.amounts(for: partial, byItems: true))
        XCTAssertEqual(ReceiptPosting.amounts(for: partial, byItems: false), [340])
    }

    func testRuleSuggestionsAndUnknowns() {
        XCTAssertEqual(ReceiptCategoryRule.suggest("乾 電 池"), .supplies)
        XCTAssertEqual(ReceiptCategoryRule.suggest("牛奶"), .drinks)
        XCTAssertEqual(ReceiptCategoryRule.suggest("紅茶及衛生紙"), nil)
        XCTAssertEqual(ReceiptCategoryRule.suggest("A231X 特價品"), nil)
        XCTAssertNil(ReceiptCategoryRule.suggest("口罩"))
    }
}
