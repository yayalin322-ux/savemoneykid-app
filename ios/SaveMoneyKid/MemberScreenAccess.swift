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
    let stagingGate: MemberStagingGate?
    private let acquire: (MemberScreenIdentity) async throws -> MemberAccountContract.Session
    private let activate: (MemberScreenIdentity) async throws -> Void
    private let verify: (MemberScreenIdentity) async throws -> Void

    init(contract: MemberAccountContract, stagingGate: MemberStagingGate? = nil,
         acquire: @escaping (MemberScreenIdentity) async throws -> MemberAccountContract.Session,
         connect: @escaping (MemberScreenIdentity) async throws -> Void,
         verify: @escaping (MemberScreenIdentity) async throws -> Void) {
        self.contract = contract
        self.stagingGate = stagingGate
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

/// Temporary QA access lives only in this process. Never persists the value or shows it after entry.
@MainActor
final class MemberStagingGate: ObservableObject {
    static let header = "X-SMK-Test-Access"
    @Published private(set) var configured = false
    private var secret: String?

    func use(_ value: String) -> Bool {
        guard !value.isEmpty, value.utf8.count <= 1024, value.utf8.allSatisfy({ (0x21...0x7e).contains($0) }) else {
            return false
        }
        secret = value
        configured = true
        return true
    }

    func snapshot() -> String? { secret }

    func clear() { secret = nil; configured = false }
}

#if DEBUG
@MainActor
struct MemberStagingGateView: View {
    @ObservedObject var gate: MemberStagingGate
    @State private var input = ""
    @State private var invalid = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("私密測試站").font(SMKFont.heading(16))
            if gate.configured {
                Text("已設定這次測試的存取碼。關閉 App 後會清除。")
                Button("清除測試存取碼") { input = ""; invalid = false; gate.clear() }
                    .buttonStyle(HardButtonStyle(fill: SMKColor.card))
            } else {
                SecureField("臨時測試存取碼", text: $input)
                    .textContentType(nil).textInputAutocapitalization(.never).autocorrectionDisabled()
                    .textFieldStyle(.roundedBorder)
                Button("使用存取碼") {
                    invalid = !gate.use(input)
                    input = ""
                }.buttonStyle(HardButtonStyle(fill: SMKColor.card)).disabled(input.isEmpty)
                if invalid { Text("無法使用這個存取碼；請確認沒有多貼空格。") }
            }
        }.font(SMKFont.caption(13))
    }
}
#endif
