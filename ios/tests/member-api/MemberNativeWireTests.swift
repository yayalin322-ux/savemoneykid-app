import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import XCTest
@testable import MemberContract

final class MemberNativeWireTests: XCTestCase {
    private let origin = URL(string: "https://mock.invalid")!
    private let now = ISO8601DateFormatter().date(from: "2026-12-17T08:00:00Z")!
    private let challenge = #"{"version":1,"challengeId":"mock-id","nonce":"mock-nonce","expiresAt":"2026-12-17T08:05:00.000Z"}"#
    private let session = #"{"version":1,"tokenType":"Bearer","accessToken":"mock-token","expiresAt":"2026-12-17T08:15:00Z"}"#

    func testHandshakeAndExactScopesNeverUseCookies() async throws {
        var requests = [URLRequest]()
        let wire = try XCTUnwrap(MemberNativeWire(origin: origin, now: { self.now }) { r in
            requests.append(r)
            switch r.url?.path {
            case "/api/account/native/challenge": return .init(status: 200, body: Data(self.challenge.utf8))
            case "/api/account/native/session": return r.httpMethod == "DELETE" ? .init(status: 204, body: Data()) : .init(status: 200, body: Data(self.session.utf8))
            default: return .init(status: 200, body: Data())
            }
        })
        let signIn = try await wire.challenge(.signIn)
        XCTAssertEqual(signIn.nonce, "mock-nonce")
        let first = try await wire.exchange(signIn, proof: "mock-google-proof")
        let second = try await wire.challenge(.reauth, bearer: first.accessToken)
        _ = try await wire.exchange(second, proof: "mock-reauth-proof", bearer: first.accessToken)
        _ = try await wire.member(.init(method: .get, path: "/api/account/profile", body: nil), bearer: first.accessToken)
        try await wire.revoke(first.accessToken)
        XCTAssertTrue(requests.allSatisfy { !$0.httpShouldHandleCookies && $0.value(forHTTPHeaderField: "Cookie") == nil })
        XCTAssertEqual(requests.map { $0.value(forHTTPHeaderField: "Authorization") }, [nil, nil, "Bearer mock-token", "Bearer mock-token", "Bearer mock-token", "Bearer mock-token"])
        XCTAssertEqual(requests.map(\.httpMethod), ["POST", "POST", "POST", "POST", "GET", "DELETE"])
        func body(_ position: Int) throws -> NSDictionary {
            try XCTUnwrap(try JSONSerialization.jsonObject(with: XCTUnwrap(requests[position].httpBody)) as? NSDictionary)
        }
        XCTAssertEqual(try body(0), ["purpose": "sign_in"] as NSDictionary)
        XCTAssertEqual(try body(1), ["challengeId": "mock-id", "idToken": "mock-google-proof"] as NSDictionary)
        XCTAssertEqual(try body(2), ["purpose": "reauth"] as NSDictionary)
        XCTAssertEqual(try body(3), ["challengeId": "mock-id", "idToken": "mock-reauth-proof"] as NSDictionary)
        XCTAssertNil(requests[5].httpBody)
    }

    func testStaleProofInvalidBearerAndUnrelatedRoutesAreNotSent() async throws {
        var calls = 0
        var wall = now
        let wire = try XCTUnwrap(MemberNativeWire(origin: origin, now: { wall }) { _ in
            calls += 1
            return .init(status: 200, body: Data(self.challenge.utf8))
        })
        let issued = try await wire.challenge(.signIn)
        wall = wall.addingTimeInterval(300)
        do { _ = try await wire.exchange(issued, proof: "mock-proof"); XCTFail("Expired challenge") }
        catch MemberNativeWire.Failure.invalidProof {}
        do { _ = try await wire.challenge(.signIn, bearer: "accidental-bearer"); XCTFail("Sign in must not send bearer") }
        catch MemberNativeWire.Failure.invalidResponse {}
        do { _ = try await wire.challenge(.reauth); XCTFail("Reauth must send bearer") }
        catch MemberNativeWire.Failure.invalidResponse {}
        do { _ = try await wire.member(.init(method: .get, path: "/api/account/preferences", body: nil), bearer: "test"); XCTFail("Outside member scope") }
        catch MemberNativeWire.Failure.invalidResponse {}
        XCTAssertEqual(calls, 1)
    }

    func testAccountMismatchAndInvalidProofAreDistinctAndNotRetried() async throws {
        var count = 0
        let wire = try XCTUnwrap(MemberNativeWire(origin: origin, now: { self.now }) { _ in
            count += 1
            switch count {
            case 1: return .init(status: 200, body: Data(self.challenge.utf8))
            case 2: return .init(status: 409, body: Data(#"{"error":"account_mismatch"}"#.utf8))
            default: return .init(status: 401, body: Data(#"{"error":"invalid_google_proof"}"#.utf8))
            }
        })
        let issued = try await wire.challenge(.reauth, bearer: "old")
        do { _ = try await wire.exchange(issued, proof: "other", bearer: "old"); XCTFail("Different Google subject") }
        catch MemberNativeWire.Failure.changedAccount {}
        XCTAssertEqual(count, 2)
        do { _ = try await wire.exchange(issued, proof: "replayed", bearer: "old"); XCTFail("Expected rejection") }
        catch MemberNativeWire.Failure.invalidProof {}
        XCTAssertEqual(count, 3)
        for bad in ["http://mock.invalid", "https://mock.invalid/api", "https://user@mock.invalid", "https://mock.invalid/?via=other"] {
            XCTAssertNil(MemberNativeWire(origin: URL(string: bad)!) { _ in throw MemberNativeWire.Failure.disabled })
        }
    }

    func testDraftImportAndThreeWayConflictProtectServerValues() {
        let base = MemberProfileSnapshot(revision: 1, profile: .init(gender: "base", occupation: "student"))
        let phone = MemberProfileDraft(gender: "local", birthDate: "2000-02-29", occupation: "retired")
        XCTAssertEqual(MemberProfileMerge.importMissing(from: phone, into: base),
                       .init(gender: "base", birthDate: "2000-02-29", occupation: "student"))
        let redacted = MemberProfileSnapshot(revision: 2, profile: .init(), occupationNeedsReview: true)
        XCTAssertNil(MemberProfileMerge.importMissing(from: phone, into: redacted).occupation)
        XCTAssertNil(MemberProfileMerge.importMissing(from: .init(occupation: "local text"), into: .init(revision: 0, profile: .init())).occupation)
        let latest = MemberProfileSnapshot(revision: 2, profile: .init(gender: "website", occupation: "design_media"))
        let changed = MemberProfileMerge.reconcile(base: base, draft: .init(gender: "local", birthDate: "2000-02-29", occupation: "student"), latest: latest)
        XCTAssertEqual(changed.overlapping, [.gender])
        XCTAssertEqual(changed.keepingEdits, .init(gender: "local", birthDate: "2000-02-29", occupation: "design_media"))
        XCTAssertEqual(changed.keepingServerOnConflicts, .init(gender: "website", birthDate: "2000-02-29", occupation: "design_media"))
    }
}
