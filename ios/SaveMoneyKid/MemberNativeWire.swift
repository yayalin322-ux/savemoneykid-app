import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Native membership HTTPS wire. Never uses the website cookie or feedback session.
struct MemberNativeWire {
    enum Failure: Error, Equatable { case disabled, credentialsRequired, changedAccount, invalidProof, unavailable, invalidResponse, status(Int) }
    enum Purpose: String, Codable { case signIn = "sign_in", reauth }
    struct Challenge: Decodable { let version: Int; let challengeId: String; let nonce: String; let expiresAt: String }
    struct Credential { let accessToken: String; let expiresAt: Date }
    typealias Send = (URLRequest) async throws -> MemberAccountContract.Response
    let origin: URL
    let now: () -> Date
    let send: Send

    init?(origin: URL, now: @escaping () -> Date = { .now }, send: @escaping Send) {
        guard let c = URLComponents(url: origin, resolvingAgainstBaseURL: false), c.scheme == "https",
              c.host != nil, c.user == nil, c.password == nil, c.query == nil, c.fragment == nil,
              c.percentEncodedPath.isEmpty || c.percentEncodedPath == "/" else { return nil }
        self.origin = origin; self.now = now; self.send = send
    }

    func challenge(_ purpose: Purpose, bearer: String? = nil) async throws -> Challenge {
        struct Body: Encodable { let purpose: Purpose }
        guard (purpose == .reauth) == (bearer != nil) else { throw Failure.invalidResponse }
        let result = try await request("POST", "/api/account/native/challenge", bearer, JSONEncoder().encode(Body(purpose: purpose)))
        try checked(result, expected: 200)
        let challenge = try JSONDecoder().decode(Challenge.self, from: result.body)
        guard challenge.version == 1, !challenge.challengeId.isEmpty, !challenge.nonce.isEmpty,
              let expiry = Self.date(challenge.expiresAt), expiry > now(), expiry.timeIntervalSince(now()) <= 330 else {
            throw Failure.invalidResponse
        }
        return challenge
    }

    func exchange(_ challenge: Challenge, proof: String, bearer: String? = nil) async throws -> Credential {
        struct Body: Encodable { let challengeId: String; let idToken: String }
        struct Wire: Decodable { let version: Int; let tokenType: String; let accessToken: String; let expiresAt: String }
        guard let expiry = Self.date(challenge.expiresAt), expiry > now(), !proof.isEmpty else { throw Failure.invalidProof }
        let result = try await request("POST", "/api/account/native/session", bearer,
                                       JSONEncoder().encode(Body(challengeId: challenge.challengeId, idToken: proof)))
        try checked(result, expected: 200)
        let wire = try JSONDecoder().decode(Wire.self, from: result.body)
        guard wire.version == 1, wire.tokenType == "Bearer", Self.validBearer(wire.accessToken),
              let expires = Self.date(wire.expiresAt), expires > now(), expires.timeIntervalSince(now()) <= 930 else {
            throw Failure.invalidResponse
        }
        return Credential(accessToken: wire.accessToken, expiresAt: expires)
    }

    func revoke(_ bearer: String) async throws {
        let result = try await request("DELETE", "/api/account/native/session", bearer, nil)
        try checked(result, expected: 204)
    }

    func member(_ request: MemberAccountContract.Request, bearer: String) async throws -> MemberAccountContract.Response {
        switch (request.path, request.method) {
        case ("/api/account/profile", .get), ("/api/account/profile", .put),
             ("/api/account/deletion", .get), ("/api/account/deletion", .post), ("/api/account/deletion", .delete):
            return try await self.request(request.method.rawValue, request.path, bearer, request.body)
        default: throw Failure.invalidResponse
        }
    }

    private func request(_ method: String, _ path: String, _ bearer: String?, _ body: Data?) async throws -> MemberAccountContract.Response {
        try Task.checkCancellation()
        guard var target = URLComponents(url: origin, resolvingAgainstBaseURL: false) else { throw Failure.disabled }
        target.path = path
        guard let url = target.url else { throw Failure.disabled }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        request.httpMethod = method
        request.httpShouldHandleCookies = false
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let body {
            request.httpBody = body
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        if let bearer {
            guard Self.validBearer(bearer) else { throw Failure.invalidResponse }
            request.setValue("Bearer \(bearer)", forHTTPHeaderField: "Authorization")
        }
        return try await send(request)
    }

    private func checked(_ result: MemberAccountContract.Response, expected: Int) throws {
        struct Envelope: Decodable { let error: String }
        guard result.status == expected else {
            let code = (try? JSONDecoder().decode(Envelope.self, from: result.body))?.error
            switch (result.status, code) {
            case (401, "invalid_google_proof"): throw Failure.invalidProof
            case (401, _): throw Failure.credentialsRequired
            case (409, "account_mismatch"): throw Failure.changedAccount
            case (404, _), (503, _): throw Failure.unavailable
            default: throw Failure.status(result.status)
            }
        }
    }

    private static func validBearer(_ token: String) -> Bool {
        !token.isEmpty && token.utf8.count <= 4096 && token.utf8.allSatisfy { (0x21...0x7e).contains($0) }
    }

    private static func date(_ iso: String) -> Date? {
        guard iso.hasSuffix("Z") || iso.hasSuffix("+00:00") else { return nil }
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = formatter.date(from: iso) { return date }
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.date(from: iso)
    }
}
