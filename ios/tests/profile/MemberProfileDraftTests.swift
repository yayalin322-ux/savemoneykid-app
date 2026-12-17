import Foundation
import XCTest
@testable import ProfileCore

final class MemberProfileDraftTests: XCTestCase {
    func testOptionalFieldsAndNoUnexpectedPayload() throws {
        let empty = try MemberProfileDraft.normalized(gender: " ", birthDate: nil, occupation: "")
        XCTAssertEqual(empty, MemberProfileDraft())
        let draft = try MemberProfileDraft.normalized(gender: " 自填 ", birthDate: "2000-02-29", occupation: " 測試職業 ")
        let data = try JSONEncoder().encode(draft)
        XCTAssertEqual(Set((try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])).keys), ["gender", "birthDate", "occupation"])
        XCTAssertEqual(try JSONDecoder().decode(MemberProfileDraft.self, from: data), draft)
        XCTAssertEqual(draft.gender, "自填")
    }

    func testBirthDateIsDateOnlyAndValidatedInTaipei() throws {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let day = try XCTUnwrap(MemberProfileDraft.date(for: "2000-02-29", now: now))
        XCTAssertEqual(MemberProfileDraft.dayString(day), "2000-02-29")
        for invalid in ["2001-02-29", "1900-01-00", "2999-01-01", "2000-2-29", "2000-02-29T00:00Z"] {
            XCTAssertThrowsError(try MemberProfileDraft.normalized(gender: "", birthDate: invalid, occupation: "", now: now))
        }
    }

    func testCapsAndSingleLine() {
        XCTAssertThrowsError(try MemberProfileDraft.normalized(gender: String(repeating: "x", count: 33), birthDate: nil, occupation: ""))
        XCTAssertThrowsError(try MemberProfileDraft.normalized(gender: "", birthDate: nil, occupation: "學生\n兼職"))
        XCTAssertThrowsError(try MemberProfileDraft.normalized(gender: "", birthDate: nil, occupation: String(repeating: "職", count: 65)))
    }
}
