import Foundation
import XCTest
@testable import MemberContract

final class MemberDeviceClaimsTests: XCTestCase {
    func testOnlyExpectedClaimsPass() throws {
        let started = Date(timeIntervalSince1970: 1000)
        let now = Date(timeIntervalSince1970: 1020)
        func inspect(aud: String, party: String, nonce: String, verified: Bool, issued: Int) throws -> MemberDeviceClaims? {
            let data = try JSONSerialization.data(withJSONObject: ["aud": aud, "azp": party, "nonce": nonce,
                "email_verified": verified, "iat": issued, "exp": 1400])
            let payload = data.base64EncodedString().replacingOccurrences(of: "=", with: "")
            return MemberDeviceClaims.inspect("mock.\(payload).not-signed", expectedAudience: "web", expectedParty: "ios",
                                              nonce: "N", started: started, now: now)
        }
        XCTAssertEqual(try inspect(aud: "web", party: "ios", nonce: "N", verified: true, issued: 1001)?.allPassed, true)
        let issues = try XCTUnwrap(inspect(aud: "ios", party: "unknown", nonce: "stale", verified: false, issued: 850))
        XCTAssertEqual(issues, .init(audience: false, authorizedParty: false, nonce: false, emailVerified: false, timestamps: false))
        XCTAssertNil(MemberDeviceClaims.inspect("invalid", expectedAudience: "web", expectedParty: "ios", nonce: "N", started: started, now: now))
    }
}
