import Foundation

/// An unlock grant and the grace timer are in memory only. System dialogs can make the
/// scene inactive without starting the timer. Only a real background transition counts.
struct AppLockState {
    static let gracePeriod: Duration = .seconds(15 * 60)
    private(set) var enabled: Bool
    private(set) var granted = false
    private(set) var attempt: UUID?
    private var backgroundStart: ContinuousClock.Instant?

    init(enabled: Bool) { self.enabled = enabled }

    var shouldLock: Bool { enabled && !granted }

    mutating func beginAttempt() -> UUID? {
        guard attempt == nil, backgroundStart == nil else { return nil }
        let id = UUID()
        attempt = id
        return id
    }

    mutating func finish(_ id: UUID, authenticated: Bool, setEnabled: Bool? = nil) -> Bool {
        guard attempt == id else { return false }
        attempt = nil
        guard authenticated else { return false }
        if let setEnabled { enabled = setEnabled }
        granted = enabled
        return true
    }

    mutating func enterBackground(at now: ContinuousClock.Instant) {
        // UIKit and SwiftUI both report the transition. The first instant is authoritative.
        if backgroundStart == nil { backgroundStart = now }
        attempt = nil
    }

    mutating func enterForeground(at now: ContinuousClock.Instant) {
        guard let started = backgroundStart else { return }
        backgroundStart = nil
        if started.duration(to: now) > Self.gracePeriod { granted = false }
    }
}
