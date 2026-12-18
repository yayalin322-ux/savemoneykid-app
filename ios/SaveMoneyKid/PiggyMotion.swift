import Foundation

/// A slow or damaged ledger is never presented as empty or writable.
enum LedgerReadState: Equatable {
    case loading, ready, unreadable
    var allowsWrites: Bool { self == .ready }

    enum Detail: Equatable { case loading, empty, entries, unreadable }
    func presentation(hasEntries: Bool) -> Detail {
        switch self {
        case .loading: return .loading
        case .unreadable: return .unreadable
        case .ready: return hasEntries ? .entries : .empty
        }
    }
}

enum LedgerSnapshotDecoder {
    /// Only an absent key means an empty ledger. Preserve corrupt or wrong-type data as an error.
    static func decode<T: Decodable>(_ stored: Any?, empty: () -> T) -> T? {
        guard let stored else { return empty() }
        guard let bytes = stored as? Data else { return nil }
        return try? JSONDecoder().decode(T.self, from: bytes)
    }
}

enum LedgerSaveMoment: Equatable {
    case newEntry, edit
    var title: String { self == .newEntry ? "已記下一筆！" : "記帳修改已儲存" }
}

/// Animates artwork only; no frame timing determines when the ledger is ready.
enum PiggyMotion: Equatable {
    case success, seated, running
    struct Frame: Equatable {
        var headX = 0.0
        var headY = 0.0
        var stride = 0.0
        var step = 0.0
        var coinY = 28.0
        var coinWidth = 1.0
        var coinVisible = true
    }
    static let successDisplay: Duration = .milliseconds(2400)
    static let successMotionEnd = 1.18

    func frame(seconds: Double, reduceMotion: Bool) -> Frame {
        guard !reduceMotion else { return Frame() }
        let t = seconds.isFinite ? max(0, seconds) : 0
        switch self {
        case .success:
            let rise = min(1, max(0, (t - 0.28) / 0.83))
            let toss = min(1, max(0, (t - 0.22) / 0.75))
            return Frame(headY: -17 * sin(.pi * rise), coinY: 23 + 24 * toss * toss,
                         coinWidth: max(0.48, abs(cos(toss * .pi))), coinVisible: t < 0.97)
        case .seated:
            return Frame(headY: 2.2 * sin(t * 2.6), stride: 2.5 * sin(t * 3.2), step: 0.8 * cos(t * 3.2))
        case .running:
            let phase = t * 2 * .pi * 2.6
            return Frame(headX: 10 * sin(t * 4), headY: -4.5 * abs(sin(phase)),
                         stride: 13 * sin(phase), step: 7 * cos(phase))
        }
    }
}

/// Shared, deterministic timing for the two field perches.
enum PiggyPerchMotion {
    struct Frame: Equatable, Codable {
        var lift = 0.0
        var pawLift = 0.0
    }

    static let duration = 1.12
    static let hold: Duration = .milliseconds(1120)

    static func frame(seconds: Double, animated: Bool) -> Frame {
        guard animated, seconds < duration else { return Frame() }
        let t = seconds.isFinite ? max(0, seconds) : 0
        let remaining = 1 - min(1, max(0, (t - 0.12) / 0.49))
        let wave = min(1, max(0, (t - 0.62) / 0.36))
        let paw = wave > 0 && wave < 1 ? 9 * sin(.pi * wave) : 0
        return Frame(lift: 18 * remaining * remaining * remaining, pawLift: paw)
    }
}
