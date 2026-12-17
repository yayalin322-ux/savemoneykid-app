import Foundation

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

    static func normalized(gender: String, birthDate: String?, occupation: String, now: Date = .now) throws -> Self {
        let gender = gender.trimmingCharacters(in: .whitespacesAndNewlines)
        let occupation = occupation.trimmingCharacters(in: .whitespacesAndNewlines)
        let draft = Self(gender: gender.isEmpty ? nil : gender, birthDate: birthDate,
                         occupation: occupation.isEmpty ? nil : occupation)
        try draft.validate(now: now)
        return draft
    }

    func validate(now: Date = .now) throws {
        if let gender, !Self.isSingleLine(gender, max: 32) { throw Validation.gender }
        if let occupation, !Self.isSingleLine(occupation, max: 64) { throw Validation.occupation }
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
