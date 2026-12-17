#if DEBUG
import SwiftUI

@MainActor
struct MemberDeviceClaimsView: View {
    @EnvironmentObject private var auth: AuthManager
    @State private var result: MemberDeviceClaims?
    @State private var note: String?
    @State private var running = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("會員登入測試（開發版）").font(SMKFont.heading(16))
            Text("只測試這支 iPhone 的 Google 登入。結果只有通過／不通過，沒有帳號或憑證，不會傳到網站，也不會動帳本。")
                .font(SMKFont.caption(13)).foregroundStyle(SMKColor.inkMuted)
            Button(running ? "驗證中…" : "測試 Google 登入") { Task { await run() } }
                .buttonStyle(HardButtonStyle(fill: SMKColor.card)).disabled(running || auth.busy)
            if let result {
                Text(result.allPassed ? "本機欄位檢查通過" : "本機欄位檢查未通過").font(SMKFont.heading(15))
                item("Web client（aud）", result.audience)
                item("iOS client（azp）", result.authorizedParty)
                item("本次驗證碼（nonce）", result.nonce)
                item("Google 信箱已驗證", result.emailVerified)
                item("簽發與到期時間", result.timestamps)
            }
            if let note { Text(note).font(SMKFont.caption(13)).foregroundStyle(SMKColor.inkMuted) }
        }
    }

    private func item(_ title: String, _ passed: Bool) -> some View {
        HStack { Text(title); Spacer(); Text(passed ? "通過" : "不通過") }.font(SMKFont.caption(13))
    }

    private func run() async {
        guard !running, let identity = auth.memberScreenIdentity else { return }
        running = true; result = nil; note = nil
        defer { running = false }
        do { result = try await auth.runMemberDeviceClaimsCheck(identity: identity) }
        catch {
            guard auth.memberScreenIdentity == identity else { return }
            note = "這次沒有檢查結果。請用目前 App 裡登入的同一個 Google 帳號重試。"
        }
    }
}
#endif
