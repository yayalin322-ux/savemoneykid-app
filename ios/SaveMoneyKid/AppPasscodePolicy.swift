import Foundation

enum AppPasscodePolicy {
    static func valid(_ input: String) -> Bool {
        input.utf8.count == 6 && input.utf8.allSatisfy { (48...57).contains($0) }
    }

    static func eligibleForSetup(_ input: String) -> Bool {
        guard valid(input), Set(input).count > 1 else { return false }
        let digits = input.utf8.map { Int($0) - 48 }
        let steps = zip(digits, digits.dropFirst()).map { ($1 - $0 + 10) % 10 }
        return !steps.allSatisfy { $0 == 1 } && !steps.allSatisfy { $0 == 9 }
    }

    struct Attempts: Codable, Equatable {
        private(set) var failures = 0
        private(set) var blockedUntil: Date?

        func remaining(now: Date) -> Int {
            guard let end = blockedUntil else { return 0 }
            return Int(min(1_800, max(0, end.timeIntervalSince(now).rounded(.up))))
        }

        mutating func recordFailure(now: Date) {
            guard remaining(now: now) == 0 else { return }
            failures = min(50, failures + 1)
            if failures >= 5 {
                let delay = min(1_800, 30 * (1 << min(failures - 5, 6)))
                blockedUntil = now.addingTimeInterval(TimeInterval(delay))
            }
        }
    }
}
