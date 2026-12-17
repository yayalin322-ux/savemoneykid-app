import Foundation

/// Stable Website/App wire values. Keep declaration order aligned with the website picker.
enum MemberOccupation: String, CaseIterable, Identifiable {
    case student
    case techEngineering = "tech_engineering"
    case manufacturing
    case financeInsurance = "finance_insurance"
    case educationResearch = "education_research"
    case healthcareCare = "healthcare_care"
    case publicSafety = "public_safety"
    case adminHR = "admin_hr"
    case salesMarketing = "sales_marketing"
    case retailServices = "retail_services"
    case foodHospitality = "food_hospitality"
    case designMedia = "design_media"
    case construction
    case logisticsTransport = "logistics_transport"
    case agriculture
    case freelance
    case selfEmployed = "self_employed"
    case householdCare = "household_care"
    case jobSeeking = "job_seeking"
    case retired
    case other

    var id: String { rawValue }

    var title: String {
        switch self {
        case .student: "學生"
        case .techEngineering: "資訊科技／工程"
        case .manufacturing: "製造／技術"
        case .financeInsurance: "金融／保險"
        case .educationResearch: "教育／研究"
        case .healthcareCare: "醫療／照護"
        case .publicSafety: "公務／軍警消"
        case .adminHR: "行政／人資"
        case .salesMarketing: "業務／行銷"
        case .retailServices: "零售／服務"
        case .foodHospitality: "餐飲／旅宿"
        case .designMedia: "設計／媒體"
        case .construction: "建築／營造"
        case .logisticsTransport: "物流／運輸"
        case .agriculture: "農林漁牧"
        case .freelance: "自由工作者"
        case .selfEmployed: "自營／創業"
        case .householdCare: "家務／家庭照顧"
        case .jobSeeking: "待業／求職中"
        case .retired: "退休"
        case .other: "其他"
        }
    }
}

/// Local-only preview. This shape is not a production profile API contract.
struct MemberProfileDraft: Codable, Equatable {
    var gender: String? = nil
    var birthDate: String? = nil
    var occupation: String? = nil

    enum Validation: Error { case gender, birthDate, occupation }

    static var taipeiCalendar: Calendar {
        var value = Calendar(identifier: .gregorian)
        value.timeZone = TimeZone(identifier: "Asia/Taipei") ?? TimeZone(secondsFromGMT: 8 * 3600)!
        return value
    }

    var occupationChoice: MemberOccupation? { occupation.flatMap(MemberOccupation.init(rawValue:)) }
    var occupationNeedsReview: Bool { occupation != nil && occupationChoice == nil }

    static func normalized(gender: String, birthDate: String?, occupation: MemberOccupation?, now: Date = .now) throws -> Self {
        let gender = gender.trimmingCharacters(in: .whitespacesAndNewlines)
        let draft = Self(gender: gender.isEmpty ? nil : gender, birthDate: birthDate,
                         occupation: occupation?.rawValue)
        try draft.validate(now: now)
        return draft
    }

    /// Keep the old local string out of the picker and never silently overwrite it with nil.
    /// This is local storage only: a draft with an old value cannot pass wire validation.
    func preservingLocalOccupation(from original: Self, clearLegacy: Bool) -> Self {
        guard occupation == nil, original.occupationNeedsReview, !clearLegacy else { return self }
        var copy = self
        copy.occupation = original.occupation
        return copy
    }

    func validate(now: Date = .now) throws {
        if let gender, !Self.isSingleLine(gender, max: 32) { throw Validation.gender }
        guard !occupationNeedsReview else { throw Validation.occupation }
        if let birthDate, Self.date(for: birthDate, now: now) == nil { throw Validation.birthDate }
    }

    static func dayString(_ date: Date) -> String {
        let parts = taipeiCalendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    static func date(for day: String, now: Date = .now) -> Date? {
        let bits = day.split(separator: "-", omittingEmptySubsequences: false)
        guard bits.map(\.count) == [4, 2, 2], bits.allSatisfy({ $0.utf8.allSatisfy { (48...57).contains($0) } }),
              let year = Int(bits[0]), (1900...9999).contains(year), let month = Int(bits[1]), let days = Int(bits[2]),
              let date = taipeiCalendar.date(from: DateComponents(year: year, month: month, day: days)),
              dayString(date) == day, date <= taipeiCalendar.startOfDay(for: now) else { return nil }
        return date
    }

    private static func isSingleLine(_ text: String, max: Int) -> Bool {
        text.count <= max && !text.unicodeScalars.contains {
            CharacterSet.controlCharacters.contains($0) || CharacterSet.newlines.contains($0)
        }
    }
}
