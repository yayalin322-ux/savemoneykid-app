import SwiftUI
import Security
import GoogleSignIn
import AuthenticationServices

// MARK: - 帳號登入(Google 用 savemoneykid-app 專案的 iOS 用戶端;Apple 用 Sign in with Apple)
// 兩家的 ID token 都存 Keychain,之後用來換網站 session(同步 API v1)。

@MainActor
final class AuthManager: ObservableObject {
    static let shared = AuthManager()
    private static let memberServerClientID = "873057574293-k0vjuf7etvvukuqurbpndkee5c3hp0hb.apps.googleusercontent.com"

    struct Profile: Codable, Equatable {
        /// "google" 或 "apple"。
        let provider: String
        let sub: String
        let email: String
        let name: String
    }

    @Published private(set) var profile: Profile?
    @Published private(set) var identityGeneration = UUID()
    @Published private(set) var busy = false
    @Published var lastError: String?
    private let profileKey = "smk.accountProfile.v1"

    private init() {
        if let data = UserDefaults.standard.data(forKey: profileKey),
           let saved = try? JSONDecoder().decode(Profile.self, from: data) {
            profile = saved
        }
    }

    private func saveProfile(_ value: Profile) {
        if profile?.provider != value.provider || profile?.sub != value.sub { identityGeneration = UUID() }
        profile = value
        if let data = try? JSONEncoder().encode(value) {
            UserDefaults.standard.set(data, forKey: profileKey)
        }
        lastError = nil
    }

    // MARK: Google

    /// App 啟動時還原登入狀態。
    func restore() async {
        guard let expected = profile, expected.provider == "google", !expected.sub.isEmpty,
              GIDSignIn.sharedInstance.hasPreviousSignIn() else { return }
        let generation = identityGeneration
        do {
            let user = try await GIDSignIn.sharedInstance.restorePreviousSignIn().user
            guard generation == identityGeneration, user.userID == expected.sub else { return }
            if let token = user.idToken?.tokenString { GoogleTokenVault.save(token) }
        } catch { /* Do not reuse a cached token if Google auth fails. */ }
    }

    func signInWithGoogle() async {
        guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let root = scene.windows.first?.rootViewController else { return }
        busy = true
        defer { busy = false }
        do {
            let result = try await GIDSignIn.sharedInstance.signIn(withPresenting: root)
            let user = result.user
            saveProfile(Profile(provider: "google", sub: user.userID ?? "",
                                email: user.profile?.email ?? "",
                                name: user.profile?.name ?? ""))
            if let token = user.idToken?.tokenString { GoogleTokenVault.save(token) }
        } catch {
            lastError = "Google 沒有登入成功，請再試一次。"
        }
    }

    /// Member challenge proof is never read from cache, restored, or refreshed. Do not promote
    /// a different chosen Google account to the App identity or exchange its proof.
    func interactiveMemberGoogleProof(nonce: String, identity: MemberScreenIdentity) async throws -> String {
        guard memberScreenIdentity == identity, !nonce.isEmpty, !busy,
              let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene })
                  .first(where: { $0.activationState == .foregroundActive }),
              var presenter = scene.windows.first(where: \.isKeyWindow)?.rootViewController else {
            throw MemberNativeWire.Failure.credentialsRequired
        }
        while let presented = presenter.presentedViewController, !presented.isBeingDismissed { presenter = presented }
        busy = true
        defer { busy = false }
        let shared = GIDSignIn.sharedInstance
        let prior = shared.configuration
        guard let client = Bundle.main.object(forInfoDictionaryKey: "GIDClientID") as? String else {
            throw MemberNativeWire.Failure.disabled
        }
        // Scoped to the native challenge only. Do not alter the existing Google/feedback
        // project configuration. Feedback compatibility still needs real-device verification.
        shared.configuration = GIDConfiguration(clientID: client, serverClientID: Self.memberServerClientID)
        defer { shared.configuration = prior }
        let result: GIDSignInResult = try await withCheckedThrowingContinuation { continuation in
            shared.signIn(withPresenting: presenter, hint: profile?.email,
                                            additionalScopes: nil, nonce: nonce) { result, error in
                if let error { continuation.resume(throwing: error) }
                else if let result { continuation.resume(returning: result) }
                else { continuation.resume(throwing: MemberNativeWire.Failure.invalidProof) }
            }
        }
        try Task.checkCancellation()
        guard memberScreenIdentity == identity else { throw MemberNativeWire.Failure.changedAccount }
        guard result.user.userID == identity.subject else {
            // SDK interactive login can replace its saved user. Do not leave a mismatched
            // Google credential available to existing features while the App account is unchanged.
            GIDSignIn.sharedInstance.signOut()
            GoogleTokenVault.clear()
            throw MemberNativeWire.Failure.changedAccount
        }
        guard let token = result.user.idToken?.tokenString else { throw MemberNativeWire.Failure.invalidProof }
        return token
    }

    #if DEBUG
    func runMemberDeviceClaimsCheck(identity: MemberScreenIdentity) async throws -> MemberDeviceClaims {
        var random = [UInt8](repeating: 0, count: 32)
        let generated = random.withUnsafeMutableBytes { bytes in
            SecRandomCopyBytes(kSecRandomDefault, bytes.count, bytes.baseAddress!)
        }
        guard generated == errSecSuccess,
              let clientID = Bundle.main.object(forInfoDictionaryKey: "GIDClientID") as? String else {
            throw MemberNativeWire.Failure.unavailable
        }
        let nonce = Data(random).base64EncodedString().replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
        let started = Date.now
        let proof = try await interactiveMemberGoogleProof(nonce: nonce, identity: identity)
        guard let outcome = MemberDeviceClaims.inspect(proof, expectedAudience: Self.memberServerClientID,
                expectedParty: clientID, nonce: nonce, started: started, now: .now) else {
            throw MemberNativeWire.Failure.invalidProof
        }
        return outcome
    }
    #endif

    // MARK: Apple

    /// SignInWithAppleButton 的授權結果交給這裡處理。
    func handleApple(result: Result<ASAuthorization, Error>) {
        switch result {
        case .success(let authorization):
            guard let credential = authorization.credential as? ASAuthorizationAppleIDCredential else { return }
            if let tokenData = credential.identityToken,
               let token = String(data: tokenData, encoding: .utf8) {
                AppleTokenVault.save(token)
            }
            // Apple 只在第一次授權給姓名和 email;之後沿用本機存的資料。
            let name = [credential.fullName?.givenName, credential.fullName?.familyName]
                .compactMap { $0 }.joined()
            let previous = profile?.provider == "apple" && profile?.sub == credential.user ? profile : nil
            saveProfile(Profile(provider: "apple", sub: credential.user,
                                email: credential.email ?? previous?.email ?? "",
                                name: name.isEmpty ? (previous?.name ?? "") : name))
        case .failure(let error):
            if (error as? ASAuthorizationError)?.code != .canceled {
                lastError = "Apple 沒有登入成功，請再試一次。"
            }
        }
    }

    /// 取新鮮的 Google ID token(過期會刷新);沒有 Google 登入或刷新失敗回 nil。
    /// 回報會話換取專用;token 只存 Keychain,不進日誌。
    func freshGoogleIDToken() async -> String? {
        guard profile?.provider == "google",
              let user = GIDSignIn.sharedInstance.currentUser else { return nil }
        do {
            try await user.refreshTokensIfNeeded()
            if let token = user.idToken?.tokenString {
                GoogleTokenVault.save(token)
                return token
            }
        } catch { /* 刷新失敗就當沒有 */ }
        return nil
    }

    // MARK: 登出

    func signOut() {
        if profile?.provider == "google" { GIDSignIn.sharedInstance.signOut() }
        identityGeneration = UUID()
        profile = nil
        UserDefaults.standard.removeObject(forKey: profileKey)
        GoogleTokenVault.clear()
        AppleTokenVault.clear()
        FeedbackSessionVault.clear() // 回報會話跟著帳號走,登出即失效
    }
}

/// Google ID token 只存 Keychain(同步 API 上線後用來換 session)。
enum GoogleTokenVault {
    private static let service = "tw.savemoneykid.app.google"
    private static let account = "idToken"

    static func save(_ token: String) { TokenVault.save(token, service: service, account: account) }
    static func load() -> String? { TokenVault.load(service: service, account: account) }
    static func clear() { TokenVault.clear(service: service, account: account) }
}

/// Apple identity token 只存 Keychain。
enum AppleTokenVault {
    private static let service = "tw.savemoneykid.app.apple"
    private static let account = "identityToken"

    static func save(_ token: String) { TokenVault.save(token, service: service, account: account) }
    static func load() -> String? { TokenVault.load(service: service, account: account) }
    static func clear() { TokenVault.clear(service: service, account: account) }
}

/// Keychain 通用存取。
enum TokenVault {
    static func save(_ token: String, service: String, account: String) {
        let base: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(base as CFDictionary)
        var insert = base
        insert[kSecValueData as String] = Data(token.utf8)
        SecItemAdd(insert as CFDictionary, nil)
    }

    static func load(service: String, account: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true
        ]
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func clear(service: String, account: String) {
        let base: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(base as CFDictionary)
    }
}
