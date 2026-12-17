import SwiftUI

/// The shipped preview passes no service. Later, wire actions only to the verified member API.
@MainActor
struct AccountDeletionEntryView: View {
    struct Actions {
        let refresh: () async throws -> AccountDeletionStatus
        let request: () async throws -> AccountDeletionStatus
        let cancel: () async throws -> AccountDeletionStatus
        let login: () async throws -> Void
        let reauthenticate: () async throws -> Void
    }

    @State private var status: AccountDeletionStatus
    @State private var confirmingRequest = false
    @State private var needsRefresh = false
    @State private var sending = false
    @State private var error: String?
    @State private var verification: Verification?
    private let actions: Actions?

    private enum Action { case request, cancel }
    private enum Verification { case signIn, recent }

    init(status: AccountDeletionStatus = .unavailable, actions: Actions? = nil) {
        _status = State(initialValue: status)
        self.actions = actions
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 10) {
                    Label("申請刪除帳號", systemImage: "person.crop.circle.badge.minus").font(SMKFont.heading())
                    Text("這是自助申請，不用人工審核。提交後有 30 天緩衝期，可以在此取消；到期後會自動刪除會員帳號。")
                        .font(SMKFont.body(15)).foregroundStyle(SMKColor.inkMuted)
                    Text("刪除會員帳號不會替你刪除 Google 帳號，也不會在這裡清除手機帳本。")
                        .font(SMKFont.caption(13)).foregroundStyle(SMKColor.inkMuted)
                }
                .padding(16).hardCard(fill: SMKColor.peach)
                statusCard
                if let error { Text(error).font(SMKFont.caption(13)).foregroundStyle(SMKColor.coral) }
                if sending { ProgressView("處理中…") }
                if let verification, actions != nil {
                    Button(verification == .recent ? "重新驗證 Google 帳號" : "驗證會員登入") {
                        Task { await verify(verification) }
                    }.buttonStyle(HardButtonStyle()).disabled(sending)
                }
                if needsRefresh, verification == nil, actions != nil {
                    Button("重新查看申請狀態") { Task { await refresh() } }
                        .buttonStyle(HardButtonStyle(fill: SMKColor.card, isEnabled: !sending)).disabled(sending)
                }
            }
            .foregroundStyle(SMKColor.ink).padding(16).padding(.bottom, 24)
        }
        .background(SMKColor.paper.ignoresSafeArea())
        .task { if actions != nil { await refresh() } }
        .confirmationDialog("確認提出刪除申請？", isPresented: $confirmingRequest, titleVisibility: .visible) {
            Button("提出申請", role: .destructive) { Task { await execute(.request) } }
            Button("返回", role: .cancel) {}
        } message: {
            Text("送出後有 30 天可取消，不會立刻刪除。")
        }
    }

    private var statusCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            switch status {
            case .loading:
                Text("正在查看申請狀態").font(SMKFont.heading(16))
            case .expiryUnconfirmed:
                Text("取消期限已過").font(SMKFont.heading(16))
                Text("目前查不到處理結果。這不代表帳號已刪除。")
                    .font(SMKFont.caption(13)).foregroundStyle(SMKColor.inkMuted)
            case .unavailable:
                Label("App 目前還不能送出", systemImage: "clock").font(SMKFont.heading(16))
                Text("等 App 接通網站會員服務，就能在這裡提出申請、查看期限或取消。此畫面沒有送出任何申請。")
                    .font(SMKFont.caption(13)).foregroundStyle(SMKColor.inkMuted)
            case .signedOut:
                Text("請先登入會員").font(SMKFont.heading(16))
                Text("只有登入並驗證帳號後，才能查看或變更刪除申請。")
                    .font(SMKFont.caption(13)).foregroundStyle(SMKColor.inkMuted)
            case .eligible, .cancelled:
                if status == .cancelled { Text("刪除申請已取消").font(SMKFont.heading(16)) }
                Button("提出刪除申請") { confirmingRequest = true }
                    .buttonStyle(HardButtonStyle(fill: SMKColor.peach, isEnabled: actions != nil && !sending && !needsRefresh))
                    .disabled(actions == nil || sending || needsRefresh)
            case .pending(let deadline):
                TimelineView(.periodic(from: .now, by: 15)) { timeline in
                    VStack(alignment: .leading, spacing: 10) {
                        Text(status.canCancel(at: timeline.date) ? "已申請，仍可取消" : "取消期限已過")
                            .font(SMKFont.heading(16))
                        Text("可取消至：\\(deadline.formatted(date: .abbreviated, time: .shortened))")
                            .font(SMKFont.body(14)).foregroundStyle(SMKColor.inkMuted)
                        if !status.canCancel(at: timeline.date) {
                            Text("等待會員服務確認刪除結果；此畫面不代表帳號已刪除。")
                                .font(SMKFont.caption(13)).foregroundStyle(SMKColor.inkMuted)
                        }
                        Button("取消刪除申請") { Task { await execute(.cancel) } }
                            .buttonStyle(HardButtonStyle(fill: SMKColor.card,
                                isEnabled: actions != nil && !sending && !needsRefresh && status.canCancel(at: timeline.date)))
                            .disabled(actions == nil || sending || needsRefresh || !status.canCancel(at: timeline.date))
                    }
                }
            case .completed:
                Text("會員服務已確認刪除帳號").font(SMKFont.heading(16))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16).hardCard()
    }

    private func taipeiDeadline(_ deadline: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_TW")
        formatter.timeZone = MemberProfileDraft.taipeiCalendar.timeZone
        formatter.dateFormat = "yyyy/MM/dd HH:mm"
        return formatter.string(from: deadline)
    }

    private func refresh() async {
        guard let actions, !sending else { return }
        needsRefresh = true; sending = true; error = nil
        defer { sending = false }
        do { status = try await actions.refresh(); needsRefresh = false; verification = nil }
        catch { handle(error, afterMutation: false) }
    }

    private func execute(_ action: Action) async {
        guard let actions, !sending, !needsRefresh else { return }
        guard action == .request ? status.canRequest : status.canCancel(at: .now) else { return }
        sending = true; error = nil
        defer { sending = false }
        do {
            // Only the service supplies success, deadline and final state.
            switch action {
            case .request: status = try await actions.request()
            case .cancel: status = try await actions.cancel()
            }
        } catch MemberAccountError.deletionReauthRequired {
            verification = .recent
            error = "提出申請前要用同一個 Google 帳號重新驗證。驗證後請再確認是否送出。"
            needsRefresh = true
        } catch MemberConnectedDeletionChange.status(let latest) {
            status = latest
            error = "申請已在其他地方變更。這次沒有取消任何申請，請先查看目前的狀態。"
            needsRefresh = true
        } catch { handle(error, afterMutation: true) }
    }

    private func verify(_ kind: Verification) async {
        guard let actions, !sending else { return }
        sending = true; error = nil
        do {
            if kind == .recent { try await actions.reauthenticate() }
            else { try await actions.login() }
            verification = nil
            sending = false
            await refresh() // A new confirmation, never a replay of the original POST.
        } catch {
            sending = false
            if case MemberNativeWire.Failure.changedAccount = error {
                self.error = "請選原本的 Google 帳號。沒有變更刪除申請。"
            } else {
                verification = nil
                handle(error, afterMutation: false)
            }
        }
    }

    private func handle(_ failure: Error, afterMutation: Bool) {
        needsRefresh = true
        switch failure {
        case MemberNativeWire.Failure.credentialsRequired, MemberAccountError.sessionChanged:
            verification = .signIn
            error = "會員驗證已失效。請用原本的 Google 帳號登入後查看狀態。"
        default:
            error = afterMutation ? "未能確認結果。請先重新查看會員服務狀態，不要重複送出。"
                                  : "暫時查不到會員服務的狀態，請稍後重試。"
        }
    }
}
