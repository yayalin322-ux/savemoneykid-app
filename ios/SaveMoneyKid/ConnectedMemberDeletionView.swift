import SwiftUI

@MainActor
struct ConnectedMemberDeletionView: View {
    let access: MemberScreenAccess
    let identity: MemberScreenIdentity
    @EnvironmentObject private var auth: AuthManager
    @State private var pending: MemberDeletionSnapshot?
    @State private var observedExpired = false

    var body: some View {
        AccountDeletionEntryView(status: .loading, actions: .init(
            refresh: refresh, request: request, cancel: cancel,
            login: { try await access.connect(identity) },
            reauthenticate: { try await access.reauthenticate(identity) }))
            .environment(\.timeZone, MemberProfileDraft.taipeiCalendar.timeZone)
    }

    private func refresh() async throws -> AccountDeletionStatus {
        if let pending, !pending.canCancel(at: .now) { observedExpired = true }
        let verified = try await access.session(for: identity)
        let latest = try await access.contract.getDeletion(for: verified)
        try checkIdentity()
        pending = latest
        if let latest { return .pending(cancelBy: latest.scheduledFor) }
        return observedExpired ? .expiryUnconfirmed : .eligible
    }

    private func request() async throws -> AccountDeletionStatus {
        guard !observedExpired else { return .expiryUnconfirmed }
        let verified = try await access.session(for: identity)
        let requested = try await access.contract.requestDeletion(for: verified)
        try checkIdentity()
        pending = requested
        return .pending(cancelBy: requested.scheduledFor)
    }

    private func cancel() async throws -> AccountDeletionStatus {
        guard let pending else { throw MemberAccountError.invalidResponse }
        let verified = try await access.session(for: identity)
        do {
            try await access.contract.cancelDeletion(for: verified, pending: pending)
            try checkIdentity()
            self.pending = nil
            return .cancelled
        } catch MemberAccountError.deletionChanged(let latest) {
            try checkIdentity()
            self.pending = latest
            // Never present a conflicting response as a success, even if the new state is none.
            throw MemberConnectedDeletionChange.status(latest.map { .pending(cancelBy: $0.scheduledFor) } ?? .eligible)
        }
    }

    private func checkIdentity() throws {
        guard auth.memberScreenIdentity == identity, !Task.isCancelled else { throw MemberAccountError.sessionChanged }
    }
}

enum MemberConnectedDeletionChange: Error { case status(AccountDeletionStatus) }
