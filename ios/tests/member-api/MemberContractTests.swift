import Foundation
import XCTest
@testable import MemberContract

final class MemberContractTests: XCTestCase {
    private let a = MemberAccountContract.Session(subject: "mock-a", generation: UUID())
    private let b = MemberAccountContract.Session(subject: "mock-b", generation: UUID())
    private let none = #"{"version":1,"status":"none","requestId":null,"requestedAt":null,"scheduledFor":null}"#
    private let pending = #"{"version":1,"status":"pending","requestId":"mock-delete","requestedAt":"2026-12-10T02:03:04Z","scheduledFor":"2027-01-09T02:03:04.000Z"}"#
    private let empty = #"{"version":1,"revision":0,"profile":{"gender":null,"birthDate":null,"occupation":null}}"#
    private func response(_ json: String, status: Int = 200) -> MemberAccountContract.Response {
        .init(status: status, body: Data(json.utf8))
    }
    private func object(_ body: Data?) throws -> NSDictionary {
        try XCTUnwrap(try JSONSerialization.jsonObject(with: XCTUnwrap(body)) as? NSDictionary)
    }

    @MainActor
    func testProfileLoadAndSaveSendsOnlyTheThreeFieldsWithNulls() async throws {
        var requests: [MemberAccountContract.Request] = []
        let profile = MemberProfileDraft(birthDate: "2000-02-29")
        let client = MemberAccountContract(session: { self.a }) { request, bound in
            XCTAssertEqual(bound, self.a)
            requests.append(request)
            if request.method == .get { return self.response(self.empty) }
            let saved = try JSONEncoder().encode(MemberProfileSnapshot(revision: 1, profile: profile))
            return .init(status: 200, body: saved)
        }
        let initial = try await client.getProfile(for: a)
        XCTAssertEqual(initial, .init(revision: 0, profile: .init()))
        let saved = try await client.putProfile(for: a, revision: initial.revision, profile: profile)
        XCTAssertEqual(saved, .init(revision: 1, profile: profile))
        XCTAssertEqual(requests.map(\.method), [.get, .put])
        XCTAssertEqual(requests.map(\.path), Array(repeating: "/api/account/profile", count: 2))
        XCTAssertNil(requests.first?.body)
        let body = try object(requests.last?.body)
        XCTAssertEqual(body, ["version": 1, "revision": 0, "profile": ["gender": NSNull(), "birthDate": "2000-02-29", "occupation": NSNull()] as [String: Any]] as NSDictionary)
    }

    @MainActor
    func testProfileConflictPreservesDraftAndDoesNotRetry() async throws {
        var calls = 0
        let base = MemberProfileSnapshot(revision: 0, profile: .init())
        var edit = MemberProfileEdit(base)
        edit.draft.gender = "mock"
        let client = MemberAccountContract(session: { self.a }) { _, _ in
            calls += 1
            return self.response(#"{"error":"revision_conflict","latest":{"version":1,"revision":2,"profile":{"gender":null,"birthDate":null,"occupation":"student"}}}"#, status: 409)
        }
        do {
            _ = try await client.putProfile(for: a, revision: 0, profile: edit.draft)
            XCTFail("Expected conflict")
        } catch MemberAccountError.profileConflict(let latest) { edit.recordConflict(latest) }
        XCTAssertNil(edit.revisionForSave)
        XCTAssertEqual(edit.draft.gender, "mock")
        var replace = edit
        replace.useServerVersion()
        XCTAssertEqual(replace.draft.occupation, "student")
        edit.keepDraftAfterReview()
        XCTAssertEqual(edit.revisionForSave, 2)
        XCTAssertEqual(edit.draft.gender, "mock")
        XCTAssertEqual(calls, 1)
    }

    @MainActor
    func testInvalidLocalProfileNeverSentAndMalformedSuccessNeverAccepted() async throws {
        var calls = 0
        let client = MemberAccountContract(session: { self.a }) { _, _ in
            calls += 1
            return self.response(#"{"version":1,"revision":0,"profile":{"gender":null,"birthDate":null}}"#)
        }
        do {
            _ = try await client.putProfile(for: a, revision: 0, profile: .init(occupation: "line\nline"))
            XCTFail("Expected invalid occupation")
        } catch MemberProfileDraft.Validation.occupation {}
        XCTAssertEqual(calls, 0)
        do {
            _ = try await client.getProfile(for: a)
            XCTFail("Incomplete success must fail")
        } catch MemberAccountError.invalidResponse {}
    }

    @MainActor
    func testLegacyReviewFlagOnGetPutAndConflictAndExplicitClearBody() async throws {
        var requests: [MemberAccountContract.Request] = []
        let legacy = #"{"version":1,"revision":1,"occupationNeedsReview":true,"profile":{"gender":null,"birthDate":null,"occupation":null}}"#
        let client = MemberAccountContract(session: { self.a }) { request, _ in
            requests.append(request)
            switch requests.count {
            case 1: return self.response(legacy)
            case 2: return self.response(legacy.replacingOccurrences(of: "\"revision\":1", with: "\"revision\":2"))
            case 3:
                return self.response("{\"error\":\"revision_conflict\",\"latest\":\(legacy.replacingOccurrences(of: "\"revision\":1", with: "\"revision\":2"))}", status: 409)
            default: return self.response(self.empty.replacingOccurrences(of: "\"revision\":0", with: "\"revision\":3"))
            }
        }
        let initial = try await client.getProfile(for: a)
        XCTAssertTrue(initial.occupationNeedsReview)
        XCTAssertNil(initial.profile.occupation)
        let normal = try await client.putProfile(for: a, revision: 1, profile: initial.profile)
        XCTAssertTrue(normal.occupationNeedsReview)
        XCTAssertNil(try object(requests[1].body)["clearLegacyOccupation"])
        do {
            _ = try await client.putProfile(for: a, revision: 1, profile: initial.profile, clearLegacyOccupation: true)
            XCTFail("Expected revision conflict")
        } catch MemberAccountError.profileConflict(let latest) {
            XCTAssertTrue(latest.occupationNeedsReview)
            XCTAssertNil(latest.profile.occupation)
        }
        XCTAssertEqual(try object(requests[2].body)["clearLegacyOccupation"] as? Bool, true)
        XCTAssertEqual(requests.count, 3) // Never auto-retry the clearing intent after conflict.
        let cleared = try await client.putProfile(for: a, revision: 2, profile: normal.profile, clearLegacyOccupation: true)
        let body = try object(requests[3].body)
        XCTAssertEqual(body["clearLegacyOccupation"] as? Bool, true)
        XCTAssertTrue((body["profile"] as? NSDictionary)?["occupation"] is NSNull)
        XCTAssertNil(body["occupationNeedsReview"])
        XCTAssertFalse(cleared.occupationNeedsReview)
    }

    @MainActor
    func testReplacementSendsCodeAndDoesNotCombineWithExplicitClear() async throws {
        var calls = 0
        let replaced = MemberProfileDraft(occupation: MemberOccupation.designMedia.rawValue)
        let client = MemberAccountContract(session: { self.a }) { request, _ in
            calls += 1
            let body = try self.object(request.body)
            XCTAssertEqual((body["profile"] as? NSDictionary)?["occupation"] as? String, "design_media")
            XCTAssertNil(body["clearLegacyOccupation"])
            XCTAssertNil(body["occupationNeedsReview"])
            return .init(status: 200, body: try JSONEncoder().encode(MemberProfileSnapshot(revision: 1, profile: replaced)))
        }
        do {
            _ = try await client.putProfile(for: a, revision: 0, profile: replaced, clearLegacyOccupation: true)
            XCTFail("Cannot clear old occupation and set a new value in the same request")
        } catch MemberProfileDraft.Validation.occupation {}
        XCTAssertEqual(calls, 0)
        let result = try await client.putProfile(for: a, revision: 0, profile: replaced)
        XCTAssertEqual(calls, 1)
        XCTAssertEqual(result.profile.occupationChoice, .designMedia)
    }

    @MainActor
    func testDeletionUsesServerDeadlineAndExactMutationBodies() async throws {
        var requests: [MemberAccountContract.Request] = []
        let now = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-12-17T00:00:00Z"))
        let client = MemberAccountContract(session: { self.a }, now: { now }) { request, _ in
            requests.append(request)
            return self.response(request.method == .post ? self.pending : self.none)
        }
        let noRequest = try await client.getDeletion(for: a)
        XCTAssertNil(noRequest)
        let requested = try await client.requestDeletion(for: a)
        let repeated = try await client.requestDeletion(for: a)
        XCTAssertEqual(requested, repeated)
        XCTAssertEqual(requested.requestId, "mock-delete")
        XCTAssertTrue(requested.canCancel(at: now))
        XCTAssertFalse(requested.canCancel(at: requested.scheduledFor))
        try await client.cancelDeletion(for: a, pending: requested)
        XCTAssertEqual(requests.map(\.method), [.get, .post, .post, .delete])
        XCTAssertEqual(requests.map(\.path), Array(repeating: "/api/account/deletion", count: 4))
        XCTAssertEqual(try object(requests[1].body), ["confirm": true] as NSDictionary)
        XCTAssertNil(requests[0].body)
        XCTAssertEqual(try object(requests[3].body), ["requestId": "mock-delete"] as NSDictionary)
    }

    @MainActor
    func testDeletionConflictReturnsLatestWithoutRetryingTheReplacement() async throws {
        let now = Date(timeIntervalSince1970: 0)
        let replacement = pending.replacingOccurrences(of: "mock-delete", with: "mock-replacement")
        for current in [replacement, none] {
            var mutations = 0
            let client = MemberAccountContract(session: { self.a }, now: { now }) { request, _ in
                if request.method == .get { return self.response(self.pending) }
                XCTAssertEqual(request.method, .delete)
                XCTAssertEqual(try self.object(request.body), ["requestId": "mock-delete"] as NSDictionary)
                mutations += 1
                return self.response("{\"error\":\"deletion_request_changed\",\"latest\":\(current)}", status: 409)
            }
            let initial = try await client.getDeletion(for: a)
            let oldRequest = try XCTUnwrap(initial)
            do {
                try await client.cancelDeletion(for: a, pending: oldRequest)
                XCTFail("A changed request is not cancellation success")
            } catch MemberAccountError.deletionChanged(let latest) {
                XCTAssertEqual(latest?.requestId, current == self.none ? nil : "mock-replacement")
            }
            XCTAssertEqual(mutations, 1)
        }
    }

    @MainActor
    func testAccountChangeDiscardsResponseAndDoesNotReplay() async throws {
        var active = a
        var calls = 0
        let client = MemberAccountContract(session: { active }) { _, _ in
            calls += 1
            active = self.b
            return self.response(self.pending)
        }
        do {
            _ = try await client.requestDeletion(for: a)
            XCTFail("Expected stale operation to be dropped")
        } catch MemberAccountError.sessionChanged {}
        do {
            _ = try await client.getProfile(for: a)
            XCTFail("Expected old account to be blocked before transport")
        } catch MemberAccountError.sessionChanged {}
        XCTAssertEqual(calls, 1)
    }

    @MainActor
    func testExpiredOrDifferentSessionCancellationDoesNotCallTransport() async throws {
        var active = a
        var now = Date(timeIntervalSince1970: 0)
        var calls = 0
        let client = MemberAccountContract(session: { active }, now: { now }) { _, _ in
            calls += 1
            return self.response(self.pending)
        }
        let request = try await client.requestDeletion(for: a)
        now = request.scheduledFor
        do {
            try await client.cancelDeletion(for: a, pending: request)
            XCTFail("Expected expiry")
        } catch MemberAccountError.invalidResponse {}
        active = .init(subject: a.subject, generation: UUID())
        now = request.requestedAt
        do {
            try await client.cancelDeletion(for: active, pending: request)
            XCTFail("Expected session rotation to block cancellation")
        } catch MemberAccountError.sessionChanged {}
        XCTAssertEqual(calls, 1)
    }

    @MainActor
    func testReauthIsRecognizedWithoutRefreshingOrReplayingPost() async throws {
        var calls = 0
        let client = MemberAccountContract(session: { self.a }) { request, _ in
            XCTAssertEqual(request.method, .post)
            calls += 1
            return self.response(#"{"error":"reauth_required"}"#, status: 403)
        }
        do {
            _ = try await client.requestDeletion(for: a)
            XCTFail("Expected a screen-level reauth requirement")
        } catch MemberAccountError.deletionReauthRequired {}
        XCTAssertEqual(calls, 1)
    }

    @MainActor
    func testDeletionRejectsUnknownCompletionAndDoesNotRetryAuthError() async throws {
        var calls = 0
        let client = MemberAccountContract(session: { self.a }) { request, _ in
            calls += 1
            if request.method == .post { return self.response("{}", status: 401) }
            return self.response(#"{"version":1,"status":"completed"}"#)
        }
        do {
            _ = try await client.getDeletion(for: a)
            XCTFail("Completed is not part of proposed v1")
        } catch MemberAccountError.invalidResponse {}
        do {
            _ = try await client.requestDeletion(for: a)
            XCTFail("Expected auth error")
        } catch MemberAccountError.httpStatus(401) {}
        XCTAssertEqual(calls, 2)
    }
}
