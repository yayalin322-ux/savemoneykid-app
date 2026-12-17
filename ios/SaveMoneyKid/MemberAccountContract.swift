import Foundation

// Proposed v1 member contract. No URL, URLSession, keychain access or live service wiring.
struct MemberProfileSnapshot: Codable, Equatable {
    let version: Int
    let revision: Int
    let occupationNeedsReview: Bool
    private let fields: Fields
    var profile: MemberProfileDraft { fields.value }

    private enum CodingKeys: String, CodingKey {
        case version, revision, fields = "profile", occupationNeedsReview
    }

    init(revision: Int, profile: MemberProfileDraft, occupationNeedsReview: Bool = false) {
        version = 1
        self.revision = revision
        self.occupationNeedsReview = occupationNeedsReview
        fields = Fields(value: profile)
    }

    init(from decoder: Decoder) throws {
        let box = try decoder.container(keyedBy: CodingKeys.self)
        version = try box.decode(Int.self, forKey: .version)
        revision = try box.decode(Int.self, forKey: .revision)
        fields = try box.decode(Fields.self, forKey: .fields)
        occupationNeedsReview = try box.decodeIfPresent(Bool.self, forKey: .occupationNeedsReview) ?? false
    }

    func encodeUpdate(clearLegacyOccupation: Bool) throws -> Data {
        struct Update: Encodable {
            let version: Int
            let revision: Int
            let profile: Fields
            let clearLegacyOccupation: Bool?
        }
        return try JSONEncoder().encode(Update(version: version, revision: revision,
            profile: fields, clearLegacyOccupation: clearLegacyOccupation ? true : nil))
    }

    private struct Fields: Codable, Equatable {
        let value: MemberProfileDraft
        private enum Keys: String, CodingKey { case gender, birthDate, occupation }
        init(value: MemberProfileDraft) { self.value = value }
        init(from decoder: Decoder) throws {
            let box = try decoder.container(keyedBy: Keys.self)
            value = try MemberProfileDraft(gender: box.decode(String?.self, forKey: .gender),
                                           birthDate: box.decode(String?.self, forKey: .birthDate),
                                           occupation: box.decode(String?.self, forKey: .occupation))
        }
        func encode(to encoder: Encoder) throws {
            var box = encoder.container(keyedBy: Keys.self)
            try box.encode(value.gender, forKey: .gender)
            try box.encode(value.birthDate, forKey: .birthDate)
            try box.encode(value.occupation, forKey: .occupation)
        }
    }
}

/// Pure merge rules: importing an old phone draft fills only blank server fields, then the
/// person's explicit Save writes against the server revision. An old local free-text occupation
/// is never copied. A server occupation awaiting review counts as occupied, even if redacted.
struct MemberProfileMerge {
    enum Field: String, CaseIterable, Hashable { case gender, birthDate, occupation }

    static func importMissing(from phone: MemberProfileDraft, into snapshot: MemberProfileSnapshot) -> MemberProfileDraft {
        MemberProfileDraft(gender: snapshot.profile.gender ?? phone.gender,
                           birthDate: snapshot.profile.birthDate ?? phone.birthDate,
                           occupation: snapshot.profile.occupation ??
                                (snapshot.occupationNeedsReview ? nil : phone.occupationChoice?.rawValue))
    }

    struct Conflict {
        let latest: MemberProfileSnapshot
        let keepingEdits: MemberProfileDraft
        let keepingServerOnConflicts: MemberProfileDraft
        let overlapping: Set<Field>
    }

    static func reconcile(base: MemberProfileSnapshot, draft: MemberProfileDraft,
                          latest: MemberProfileSnapshot) -> Conflict {
        var overlaps = Set<Field>()
        var edits = latest.profile
        var server = latest.profile
        func reconcileField(_ field: Field, _ key: WritableKeyPath<MemberProfileDraft, String?>) {
            let old = base.profile[keyPath: key]
            let current = latest.profile[keyPath: key]
            let desired = draft[keyPath: key]
            guard old != desired else { return }
            let reviewChanged = field == .occupation && base.occupationNeedsReview != latest.occupationNeedsReview
            edits[keyPath: key] = desired
            if (current != old || reviewChanged) && desired != current { overlaps.insert(field) }
            else { server[keyPath: key] = desired }
        }
        reconcileField(.gender, \.gender)
        reconcileField(.birthDate, \.birthDate)
        reconcileField(.occupation, \.occupation)
        return Conflict(latest: latest, keepingEdits: edits, keepingServerOnConflicts: server, overlapping: overlaps)
    }
}

// Holds an edit against the revision it was based on. A conflict never triggers a retry.
struct MemberProfileEdit {
    private(set) var base: MemberProfileSnapshot
    var draft: MemberProfileDraft
    private(set) var conflict: MemberProfileSnapshot?

    init(_ snapshot: MemberProfileSnapshot) { base = snapshot; draft = snapshot.profile }
    var revisionForSave: Int? { conflict == nil ? base.revision : nil }
    mutating func recordConflict(_ latest: MemberProfileSnapshot) { conflict = latest }
    mutating func useServerVersion() {
        guard let conflict else { return }
        let change = MemberProfileMerge.reconcile(base: base, draft: draft, latest: conflict)
        self = Self(change.latest)
        draft = change.keepingServerOnConflicts
    }
    // Call only after the user reviews both versions. This action sends nothing.
    mutating func keepDraftAfterReview() {
        guard let conflict else { return }
        let change = MemberProfileMerge.reconcile(base: base, draft: draft, latest: conflict)
        self = Self(change.latest)
        draft = change.keepingEdits
    }
}

struct MemberDeletionSnapshot: Equatable {
    fileprivate let session: MemberAccountContract.Session
    let requestId: String
    let requestedAt: Date
    let scheduledFor: Date

    func canCancel(at now: Date) -> Bool { now < scheduledFor }
}

enum MemberAccountError: Error, Equatable {
    case sessionChanged, busy, invalidResponse, httpStatus(Int), profileConflict(MemberProfileSnapshot)
    case deletionChanged(MemberDeletionSnapshot?), deletionReauthRequired
}

@MainActor
final class MemberAccountContract {
    // Issued only after the native authentication layer has verified a server session and bound it
    // to the active Google subject. Rotate the generation on every sign-out or session replacement.
    struct Session: Equatable {
        let subject: String
        let generation: UUID
    }
    struct Request: Equatable {
        enum Method: String { case get = "GET", put = "PUT", post = "POST", delete = "DELETE" }
        let method: Method
        let path: String
        let body: Data?
    }
    struct Response { let status: Int; let body: Data }

    private let session: () -> Session?
    private let transport: (Request, Session) async throws -> Response
    private let now: () -> Date
    private var busy = false
    private let profilePath = "/api/account/profile"
    private let deletionPath = "/api/account/deletion"

    init(session: @escaping () -> Session?, now: @escaping () -> Date = { .now },
         transport: @escaping (Request, Session) async throws -> Response) {
        self.session = session
        self.transport = transport
        self.now = now
    }

    func getProfile(for expected: Session) async throws -> MemberProfileSnapshot {
        let result = try await send(.get, profilePath, expected: expected)
        try requireSuccess(result)
        return try profileSnapshot(result.body)
    }

    func putProfile(for expected: Session, revision: Int, profile: MemberProfileDraft,
                    clearLegacyOccupation: Bool = false) async throws -> MemberProfileSnapshot {
        guard revision >= 0, revision < Int.max else { throw MemberAccountError.invalidResponse }
        try profile.validate(now: now())
        guard !clearLegacyOccupation || profile.occupation == nil else { throw MemberProfileDraft.Validation.occupation }
        let body = try MemberProfileSnapshot(revision: revision, profile: profile)
            .encodeUpdate(clearLegacyOccupation: clearLegacyOccupation)
        let result = try await send(.put, profilePath, body: body, expected: expected)
        if result.status == 409 {
            struct Conflict: Decodable { let error: String; let latest: MemberProfileSnapshot }
            let conflict = try decode(Conflict.self, result.body)
            guard conflict.error == "revision_conflict", conflict.latest.revision > revision else {
                throw MemberAccountError.invalidResponse
            }
            throw MemberAccountError.profileConflict(try validated(conflict.latest))
        }
        try requireSuccess(result)
        let snapshot = try profileSnapshot(result.body)
        guard snapshot.revision == revision + 1 else { throw MemberAccountError.invalidResponse }
        return snapshot
    }

    // nil means no pending request, never proof that an account was deleted.
    func getDeletion(for expected: Session) async throws -> MemberDeletionSnapshot? {
        let result = try await send(.get, deletionPath, expected: expected)
        try requireSuccess(result)
        return try deletionSnapshot(decode(DeletionWire.self, result.body), expected: expected)
    }

    func requestDeletion(for expected: Session) async throws -> MemberDeletionSnapshot {
        struct Confirmation: Encodable { let confirm = true }
        let body = try JSONEncoder().encode(Confirmation())
        let result = try await send(.post, deletionPath, body: body, expected: expected)
        if result.status == 403 {
            struct Reauth: Decodable { let error: String }
            if (try? decode(Reauth.self, result.body))?.error == "reauth_required" {
                throw MemberAccountError.deletionReauthRequired
            }
        }
        try requireSuccess(result)
        guard let pending = try deletionSnapshot(decode(DeletionWire.self, result.body), expected: expected) else {
            throw MemberAccountError.invalidResponse
        }
        return pending
    }

    func cancelDeletion(for expected: Session, pending: MemberDeletionSnapshot) async throws {
        guard pending.session == expected else { throw MemberAccountError.sessionChanged }
        guard pending.canCancel(at: now()) else { throw MemberAccountError.invalidResponse }
        struct Cancellation: Encodable { let requestId: String }
        let body = try JSONEncoder().encode(Cancellation(requestId: pending.requestId))
        let result = try await send(.delete, deletionPath, body: body, expected: expected)
        if result.status == 409 {
            struct Conflict: Decodable { let error: String; let latest: DeletionWire? }
            if let conflict = try? decode(Conflict.self, result.body), conflict.error == "deletion_request_changed" {
                guard let latest = conflict.latest else { throw MemberAccountError.invalidResponse }
                throw MemberAccountError.deletionChanged(try deletionSnapshot(latest, expected: expected))
            }
        }
        try requireSuccess(result)
        guard try deletionSnapshot(decode(DeletionWire.self, result.body), expected: expected) == nil else {
            throw MemberAccountError.invalidResponse
        }
    }

    private func send(_ method: Request.Method, _ path: String, body: Data? = nil,
                      expected: Session) async throws -> Response {
        try Task.checkCancellation()
        guard !expected.subject.isEmpty, session() == expected else { throw MemberAccountError.sessionChanged }
        guard !busy else { throw MemberAccountError.busy }
        busy = true
        defer { busy = false }
        // The transport must use only this session's credentials; never silently switch, refresh
        // authorization and replay a mutation, or use a browser cookie or a feedback credential.
        let result = try await transport(Request(method: method, path: path, body: body), expected)
        try Task.checkCancellation()
        guard session() == expected else { throw MemberAccountError.sessionChanged }
        return result
    }

    private func requireSuccess(_ response: Response) throws {
        guard (200..<300).contains(response.status) else { throw MemberAccountError.httpStatus(response.status) }
    }

    private func profileSnapshot(_ data: Data) throws -> MemberProfileSnapshot {
        try validated(decode(MemberProfileSnapshot.self, data))
    }

    private func validated(_ snapshot: MemberProfileSnapshot) throws -> MemberProfileSnapshot {
        guard snapshot.version == 1, snapshot.revision >= 0,
              !snapshot.occupationNeedsReview || snapshot.profile.occupation == nil else {
            throw MemberAccountError.invalidResponse
        }
        do { try snapshot.profile.validate(now: now()) }
        catch { throw MemberAccountError.invalidResponse }
        return snapshot
    }

    private struct DeletionWire: Decodable {
        enum Status: String, Decodable { case none, pending }
        let version: Int
        let status: Status
        let requestId: String?
        let requestedAt: String?
        let scheduledFor: String?
    }

    private func deletionSnapshot(_ wire: DeletionWire, expected: Session) throws -> MemberDeletionSnapshot? {
        guard wire.version == 1 else { throw MemberAccountError.invalidResponse }
        switch wire.status {
        case .none:
            guard wire.requestId == nil, wire.requestedAt == nil, wire.scheduledFor == nil else {
                throw MemberAccountError.invalidResponse
            }
            return nil
        case .pending:
            guard let id = wire.requestId, !id.isEmpty,
                  let requested = utcDate(wire.requestedAt), let scheduled = utcDate(wire.scheduledFor),
                  scheduled > requested else { throw MemberAccountError.invalidResponse }
            return MemberDeletionSnapshot(session: expected, requestId: id, requestedAt: requested, scheduledFor: scheduled)
        }
    }

    private func decode<T: Decodable>(_ type: T.Type, _ data: Data) throws -> T {
        do { return try JSONDecoder().decode(type, from: data) }
        catch { throw MemberAccountError.invalidResponse }
    }

    private func utcDate(_ text: String?) -> Date? {
        guard let text, text.range(of: #"^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}(\.[0-9]+)?(Z|\+00:00)$"#,
                                    options: .regularExpression) != nil else { return nil }
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = text.contains(".") ? [.withInternetDateTime, .withFractionalSeconds] : [.withInternetDateTime]
        return formatter.date(from: text)
    }
}
