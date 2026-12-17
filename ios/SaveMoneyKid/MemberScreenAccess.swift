import SwiftUI

struct MemberScreenIdentity: Equatable {
    let subject: String
    let generation: UUID
}

/// App pages depend on a verified session provider. When absent (all public builds until QA),
/// routes continue to open the existing local profile and deletion preview. No networking here.
@MainActor
final class MemberScreenAccess {
    let contract: MemberAccountContract
    private let acquire: (MemberScreenIdentity) async throws -> MemberAccountContract.Session
    private let activate: (MemberScreenIdentity) async throws -> Void
    private let verify: (MemberScreenIdentity) async throws -> Void

    init(contract: MemberAccountContract,
         acquire: @escaping (MemberScreenIdentity) async throws -> MemberAccountContract.Session,
         connect: @escaping (MemberScreenIdentity) async throws -> Void,
         verify: @escaping (MemberScreenIdentity) async throws -> Void) {
        self.contract = contract
        self.acquire = acquire
        self.activate = connect
        self.verify = verify
    }

    func session(for identity: MemberScreenIdentity) async throws -> MemberAccountContract.Session {
        let session = try await acquire(identity)
        guard session.subject == identity.subject else { throw MemberAccountError.sessionChanged }
        return session
    }

    func connect(_ identity: MemberScreenIdentity) async throws { try await activate(identity) }

    func reauthenticate(_ identity: MemberScreenIdentity) async throws { try await verify(identity) }
}

private enum MemberScreenAccessKey: EnvironmentKey { static let defaultValue: MemberScreenAccess? = nil }

extension EnvironmentValues {
    var memberScreenAccess: MemberScreenAccess? {
        get { self[MemberScreenAccessKey.self] }
        set { self[MemberScreenAccessKey.self] = newValue }
    }
}

extension AuthManager {
    var memberScreenIdentity: MemberScreenIdentity? {
        guard let profile, profile.provider == "google", !profile.sub.isEmpty else { return nil }
        return MemberScreenIdentity(subject: profile.sub, generation: identityGeneration)
    }
}
