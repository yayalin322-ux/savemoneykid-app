import SwiftUI
import GoogleSignIn
import Security

private final class MemberNoRedirect: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

/// One staging session on this device, kept in Keychain. No browser cookies, cached Google proofs,
/// token logging, or automatic replay. Closing the process requires a new interactive session.
@MainActor
final class MemberNativeCoordinator {
    private struct Live {
        let identity: MemberScreenIdentity
        let session: MemberAccountContract.Session
        let expiresAt: Date
    }
    // Set in a reviewed staging-only revision after the exact HTTPS origin is handed over.
    private static let approvedStagingOrigin: String? = nil
    private let wire: MemberNativeWire
    private let gate: MemberStagingGate
    private unowned let auth: AuthManager
    private var current: Live?
    private var verifying = false
    private var epoch = UUID()

    private init(wire: MemberNativeWire, auth: AuthManager, gate: MemberStagingGate) {
        self.wire = wire; self.auth = auth; self.gate = gate
        MemberNativeCredentialVault.clear()
    }

    static func staging(auth: AuthManager) -> MemberNativeCoordinator? {
        #if DEBUG
        // Empty in shipped source. Only set in the Debug scheme for the approved isolated backend.
        guard let raw = approvedStagingOrigin,
              ProcessInfo.processInfo.environment["SMK_MEMBER_STAGING_ORIGIN"] == raw,
              let origin = URL(string: raw), let host = origin.host?.lowercased(),
              host != "savemoneykid.yayalin.com", host != "savemoneykid.tw" else { return nil }
        let config = URLSessionConfiguration.ephemeral
        config.httpCookieStorage = nil
        config.httpShouldSetCookies = false
        config.urlCredentialStorage = nil
        config.urlCache = nil
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        let urlSession = URLSession(configuration: config, delegate: MemberNoRedirect(), delegateQueue: nil)
        let originPort = origin.port ?? 443
        let gate = MemberStagingGate()
        guard let wire = MemberNativeWire(origin: origin, send: { original in
            guard let destination = original.url, destination.scheme == "https", destination.host?.lowercased() == host,
                  (destination.port ?? 443) == originPort, destination.path.hasPrefix("/api/account/"),
                  let access = await gate.snapshot() else { throw MemberNativeWire.Failure.disabled }
            var request = original
            request.setValue(access, forHTTPHeaderField: MemberStagingGate.header)
            let (body, response) = try await urlSession.data(for: request)
            guard let http = response as? HTTPURLResponse, http.url == request.url,
                  !(300..<400).contains(http.statusCode), body.count < 1_048_576 else { throw MemberNativeWire.Failure.invalidResponse }
            return .init(status: http.statusCode, body: body)
        }) else { return nil }
        return Self(wire: wire, auth: auth, gate: gate)
        #else
        return nil
        #endif
    }

    lazy var screenAccess: MemberScreenAccess = {
        let contract = MemberAccountContract(session: { [weak self] in self?.usable()?.session }) { [weak self] request, expected in
            guard let self, let binding = self.usable(), binding.session == expected,
                  let token = MemberNativeCredentialVault.read() else { throw MemberNativeWire.Failure.credentialsRequired }
            let result = try await self.wire.member(request, bearer: token)
            if result.status == 401 && self.current?.session == expected { self.dropLocal() }
            // Invalidation makes the outer contract reject this request's result rather than
            // allowing stale successes to render. Pages translate the stale epoch to sign-in.
            return result
        }
        return MemberScreenAccess(contract: contract, stagingGate: gate, acquire: { [weak self] identity in
            guard let self, let binding = self.usable(), binding.identity == identity else {
                throw MemberNativeWire.Failure.credentialsRequired
            }
            return binding.session
        }, connect: { [weak self] identity in
            guard let self else { throw MemberNativeWire.Failure.disabled }
            try await self.authenticate(identity, purpose: .signIn)
        }, verify: { [weak self] identity in
            guard let self else { throw MemberNativeWire.Failure.disabled }
            try await self.authenticate(identity, purpose: .reauth)
        })
    }()

    func identityDidChange() {
        guard let binding = current, binding.identity != auth.memberScreenIdentity else { return }
        let old = MemberNativeCredentialVault.read()
        dropLocal()
        if let old { Task { try? await wire.revoke(old) } }
    }

    private func usable() -> Live? {
        guard let current, current.identity == auth.memberScreenIdentity, current.expiresAt > .now else { return nil }
        return current
    }

    private func dropLocal() {
        current = nil
        epoch = UUID()
        MemberNativeCredentialVault.clear()
    }

    private func authenticate(_ identity: MemberScreenIdentity, purpose: MemberNativeWire.Purpose) async throws {
        guard auth.memberScreenIdentity == identity else { throw MemberNativeWire.Failure.changedAccount }
        guard !verifying else { throw MemberAccountError.busy }
        let existing = usable()
        if purpose == .signIn, existing != nil { return }
        let old = purpose == .reauth ? MemberNativeCredentialVault.read() : nil
        if purpose == .reauth, existing == nil || old == nil { throw MemberNativeWire.Failure.credentialsRequired }
        verifying = true
        let started = epoch
        defer { verifying = false }
        let challenge: MemberNativeWire.Challenge
        do { challenge = try await wire.challenge(purpose, bearer: old) }
        catch MemberNativeWire.Failure.credentialsRequired {
            if purpose == .reauth && current?.session == existing?.session { dropLocal() }
            throw MemberNativeWire.Failure.credentialsRequired
        }
        try check(identity, epoch: started)
        let proof = try await auth.interactiveMemberGoogleProof(nonce: challenge.nonce, identity: identity)
        try check(identity, epoch: started)
        let credential: MemberNativeWire.Credential
        do { credential = try await wire.exchange(challenge, proof: proof, bearer: old) }
        catch MemberNativeWire.Failure.credentialsRequired {
            if purpose == .reauth && current?.session == existing?.session { dropLocal() }
            throw MemberNativeWire.Failure.credentialsRequired
        }
        do {
            try check(identity, epoch: started)
            guard MemberNativeCredentialVault.write(credential.accessToken) else { throw MemberNativeWire.Failure.unavailable }
        } catch {
            // If a response arrived after sign-out, revoke only the just-issued token. This does
            // not sign into or clear any other account. No token is persisted by the catch path.
            try? await wire.revoke(credential.accessToken)
            throw error
        }
        current = Live(identity: identity, session: .init(subject: identity.subject, generation: UUID()), expiresAt: credential.expiresAt)
    }

    private func check(_ identity: MemberScreenIdentity, epoch expected: UUID) throws {
        try Task.checkCancellation()
        guard auth.memberScreenIdentity == identity, epoch == expected else { throw MemberNativeWire.Failure.changedAccount }
    }
}

private enum MemberNativeCredentialVault {
    private static var key: [String: Any] { [kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: "tw.savemoneykid.app.native-member.staging", kSecAttrAccount as String: "bearer.v1",
        kSecAttrSynchronizable as String: false] }

    static func write(_ token: String) -> Bool {
        clear()
        var record = key
        record[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        record[kSecValueData as String] = Data(token.utf8)
        return SecItemAdd(record as CFDictionary, nil) == errSecSuccess
    }

    static func read() -> String? {
        var query = key
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func clear() { SecItemDelete(key as CFDictionary) }
}
