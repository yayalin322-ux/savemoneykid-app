import Foundation
import XCTest
@testable import ProfileCore

final class MemberProfileDraftTests: XCTestCase {
    func testOptionalFieldsAndNoUnexpectedPayload() throws {
        let empty = try MemberProfileDraft.normalized(gender: " ", birthDate: nil, occupation: nil)
        XCTAssertEqual(empty, MemberProfileDraft())
        let draft = try MemberProfileDraft.normalized(gender: " 自填 ", birthDate: "2000-02-29", occupation: .student)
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
            XCTAssertThrowsError(try MemberProfileDraft.normalized(gender: "", birthDate: invalid, occupation: nil, now: now))
        }
    }

    func testGenderLimitsAndUnrecognizedOccupationDoNotPassWireValidation() {
        XCTAssertThrowsError(try MemberProfileDraft.normalized(gender: String(repeating: "x", count: 33), birthDate: nil, occupation: nil))
        XCTAssertThrowsError(try MemberProfileDraft(occupation: "學生\n兼職").validate())
        XCTAssertThrowsError(try MemberProfileDraft(occupation: "").validate())
    }

    func testOrderedWebsiteOccupationValues() {
        let expected = ["student", "tech_engineering", "manufacturing", "finance_insurance", "education_research", "healthcare_care", "public_safety", "admin_hr", "sales_marketing", "retail_services", "food_hospitality", "design_media", "construction", "logistics_transport", "agriculture", "freelance", "self_employed", "household_care", "job_seeking", "retired", "other"]
        let labels = ["學生", "資訊科技／工程", "製造／技術", "金融／保險", "教育／研究", "醫療／照護", "公務／軍警消", "行政／人資", "業務／行銷", "零售／服務", "餐飲／旅宿", "設計／媒體", "建築／營造", "物流／運輸", "農林漁牧", "自由工作者", "自營／創業", "家務／家庭照顧", "待業／求職中", "退休", "其他"]
        XCTAssertEqual(MemberOccupation.allCases.map(\.rawValue), expected)
        XCTAssertEqual(MemberOccupation.allCases.map(\.title), labels)
    }

    func testLegacyDraftNormalSavePreservesAndExplicitActionsReplaceOrClear() throws {
        let legacy = try JSONDecoder().decode(MemberProfileDraft.self, from: Data(#"{"occupation":"舊自由文字"}"#.utf8))
        XCTAssertNil(legacy.occupationChoice)
        XCTAssertTrue(legacy.occupationNeedsReview)
        let draft = try MemberProfileDraft.normalized(gender: "選填", birthDate: nil, occupation: nil)
        let kept = draft.preservingLocalOccupation(from: legacy, clearLegacy: false)
        XCTAssertEqual(kept.occupation, legacy.occupation)
        XCTAssertEqual(kept.gender, "選填")
        XCTAssertThrowsError(try kept.validate())
        XCTAssertNil(draft.preservingLocalOccupation(from: legacy, clearLegacy: true).occupation)
        let chosen = try MemberProfileDraft.normalized(gender: "", birthDate: nil, occupation: .student)
        XCTAssertEqual(chosen.preservingLocalOccupation(from: legacy, clearLegacy: false).occupation, "student")
    }
}
