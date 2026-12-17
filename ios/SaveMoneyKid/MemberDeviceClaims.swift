import Foundation

/// DEBUG QA only. Decoding local claims does not validate the JWT signature or grant a session.
/// Never store, print or send the proof; UI can display booleans only.
struct MemberDeviceClaims: Equatable {
    let audience: Bool
    let authorizedParty: Bool
    let nonce: Bool
    let emailVerified: Bool
    let timestamps: Bool

    var allPassed: Bool { audience && authorizedParty && nonce && emailVerified && timestamps }

    static func inspect(_ proof: String, expectedAudience: String, expectedParty: String,
                        nonce: String, started: Date, now: Date) -> Self? {
        struct Claims: Decodable {
            let aud: String?
            let azp: String?
            let nonce: String?
            let iat: Double?
            let exp: Double?
            let emailVerified: Bool?
            enum CodingKeys: String, CodingKey { case aud, azp, nonce, iat, exp, emailVerified = "email_verified" }
        }
        let parts = proof.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 3, parts[1].count < 32_768, !parts[1].isEmpty else { return nil }
        var b64 = parts[1].replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        b64 += String(repeating: "=", count: (4 - b64.count % 4) % 4)
        guard let data = Data(base64Encoded: b64), let claims = try? JSONDecoder().decode(Claims.self, from: data) else { return nil }
        let validTimes: Bool
        if let iat = claims.iat, let exp = claims.exp {
            validTimes = iat >= started.timeIntervalSince1970 - 30 && iat <= now.timeIntervalSince1970 + 30 &&
                exp > now.timeIntervalSince1970 && exp > iat
        } else { validTimes = false }
        return Self(audience: claims.aud == expectedAudience, authorizedParty: claims.azp == expectedParty,
                    nonce: !nonce.isEmpty && claims.nonce == nonce, emailVerified: claims.emailVerified == true, timestamps: validTimes)
    }
}
