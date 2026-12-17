import Foundation

/// A session grant is in memory only. System dialogs may make the scene inactive, but only
/// a real background transition expires the grant and invalidates an outstanding attempt.
struct AppLockState {
    private(set) var enabled: Bool
    private(set) var granted = false
    private(set) var attempt: UUID?

    init(enabled: Bool) { self.enabled = enabled }

    var shouldLock: Bool { enabled && !granted }

    mutating func beginAttempt() -> UUID? {
        guard attempt == nil else { return nil }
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

    mutating func lockForBackground() {
        granted = false
        attempt = nil
    }
}
