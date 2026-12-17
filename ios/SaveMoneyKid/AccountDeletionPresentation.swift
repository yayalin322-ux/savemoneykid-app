import Foundation

/// App presentation only. No API paths or client-side deletion scheduler.
enum AccountDeletionStatus: Equatable {
    case unavailable
    case loading
    case expiryUnconfirmed
    case signedOut
    case eligible
    case pending(cancelBy: Date)
    case cancelled
    case completed

    var canRequest: Bool { self == .eligible || self == .cancelled }

    func canCancel(at now: Date) -> Bool {
        guard case .pending(let cancelBy) = self else { return false }
        return now < cancelBy
    }
}
