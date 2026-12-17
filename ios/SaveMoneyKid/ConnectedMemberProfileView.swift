import SwiftUI

@MainActor
struct ConnectedMemberProfileView: View {
    let access: MemberScreenAccess
    let identity: MemberScreenIdentity
    @EnvironmentObject private var auth: AuthManager
    @Environment(\.scenePhase) private var scenePhase
    @State private var edit: MemberProfileEdit?
    @State private var phone = MemberProfileDraft()
    @State private var busy = false
    @State private var signInNeeded = false
    @State private var mustRead = false
    @State private var clearLegacy = false
    @State private var choosingDay = false
    @State private var confirmClearPhone = false
    @State private var day = Date.now
    @State private var banner: String?

    private var current: Bool { auth.memberScreenIdentity == identity }
    private var hasEdits: Bool { edit.map { $0.draft != $0.base.profile } ?? false }
    private var phoneSuggestion: MemberProfileDraft? {
        guard let edit, !hasEdits, !clearLegacy, edit.conflict == nil else { return nil }
        let suggestion = MemberProfileMerge.importMissing(from: phone, into: edit.base)
        return suggestion == edit.base.profile ? nil : suggestion
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 7) {
                    Label("選填 · 與網站同步", systemImage: "person.text.rectangle").font(SMKFont.heading(16))
                    Text("儲存後，同一個 Google 帳號可在網站和 App 看見這三項資料，後台也會看到。記帳、推薦偏好和使用習慣不上傳。")
                        .font(SMKFont.caption(13)).foregroundStyle(SMKColor.inkMuted)
                }.padding(16).hardCard(fill: SMKColor.peach)
                if current, let edit { form(edit) }
                if phone != MemberProfileDraft(), current {
                    Button("清除這支手機的舊草稿") { confirmClearPhone = true }
                        .font(SMKFont.caption(13)).foregroundStyle(SMKColor.coral).frame(minHeight: 44)
                        .disabled(busy)
                }
                if let banner { Text(banner).font(SMKFont.caption(13)).foregroundStyle(SMKColor.inkMuted) }
                if busy { ProgressView("處理中…") }
                if signInNeeded {
                    Button("用同一個 Google 帳號驗證") { Task { await connect() } }.buttonStyle(HardButtonStyle()).disabled(busy)
                } else if edit == nil || mustRead {
                    Button("重新讀取會員資料") { Task { await refresh() } }.buttonStyle(HardButtonStyle()).disabled(busy)
                }
            }.foregroundStyle(SMKColor.ink).padding(16).padding(.bottom, 24)
        }.background(SMKColor.paper.ignoresSafeArea())
            .task {
                if current { phone = (try? MemberProfileDraftStore.load(subject: identity.subject)) ?? .init() }
                await refresh()
            }
            .refreshable { await refresh() }
            .confirmationDialog("清除這支手機的舊草稿？", isPresented: $confirmClearPhone, titleVisibility: .visible) {
                Button("清除舊草稿", role: .destructive) { clearPhoneDraft() }
                Button("取消", role: .cancel) {}
            } message: { Text("這只會清除以前存在手機的基本資料草稿，不會改動網站資料或本機帳本。") }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active && !hasEdits && !clearLegacy && !signInNeeded {
                    Task { await refresh() }
                }
            }
    }

    private func form(_ snapshot: MemberProfileEdit) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 12) {
                Text("性別").font(SMKFont.heading(16))
                TextField("自行填寫，或留空", text: Binding(get: { edit?.draft.gender ?? "" }, set: { edit?.draft.gender = $0.isEmpty ? nil : $0 }))
                    .textFieldStyle(.roundedBorder)
                Divider()
                Text("生日").font(SMKFont.heading(16))
                Button(snapshot.draft.birthDate ?? "選擇生日") {
                    day = snapshot.draft.birthDate.flatMap { MemberProfileDraft.date(for: $0) } ?? .now
                    choosingDay.toggle()
                }.foregroundStyle(SMKColor.coral).frame(minHeight: 44)
                if choosingDay, let earliest = MemberProfileDraft.date(for: "1900-01-01") {
                    DatePicker("生日", selection: $day, in: earliest...Date.now, displayedComponents: .date)
                        .environment(\.calendar, MemberProfileDraft.taipeiCalendar)
                        .environment(\.timeZone, MemberProfileDraft.taipeiCalendar.timeZone)
                    Button("使用這個日期") { edit?.draft.birthDate = MemberProfileDraft.dayString(day); choosingDay = false }
                        .buttonStyle(HardButtonStyle(fill: SMKColor.card))
                }
                if snapshot.draft.birthDate != nil {
                    Button("清空生日") { edit?.draft.birthDate = nil; choosingDay = false }
                        .font(SMKFont.caption(13)).foregroundStyle(SMKColor.coral).frame(minHeight: 44)
                }
                Divider()
                Picker("職業", selection: Binding<MemberOccupation?>(get: { edit?.draft.occupationChoice }, set: {
                    edit?.draft.occupation = $0?.rawValue; clearLegacy = false
                })) {
                    Text("不填").tag(nil as MemberOccupation?)
                    ForEach(MemberOccupation.allCases) { choice in Text(choice.title).tag(Optional(choice)) }
                }.pickerStyle(.menu).tint(SMKColor.coral).frame(minHeight: 44)
                if snapshot.base.occupationNeedsReview && snapshot.draft.occupation == nil {
                    Text(clearLegacy ? "下次儲存會清除舊職業。" : "網站有舊格式的職業，普通儲存會保留。你也可以重新選擇或清除。")
                        .font(SMKFont.caption(13)).foregroundStyle(SMKColor.inkMuted)
                    Button(clearLegacy ? "保留舊職業" : "清除舊職業") { clearLegacy.toggle() }
                        .foregroundStyle(SMKColor.coral).frame(minHeight: 44)
                }
            }.padding(16).hardCard().disabled(busy || snapshot.conflict != nil || signInNeeded || mustRead)
            if phoneSuggestion != nil && !signInNeeded && !mustRead {
                Button("把本機草稿帶入空白欄位") {
                    if let phoneSuggestion { edit?.draft = phoneSuggestion; banner = "已帶入預覽，按儲存才會同步。" }
                }.buttonStyle(HardButtonStyle(fill: SMKColor.card)).disabled(busy)
            }
            if let latest = snapshot.conflict {
                conflictCard(snapshot, latest)
            } else if !signInNeeded && !mustRead {
                Button("儲存並同步") { Task { await save() } }
                    .buttonStyle(HardButtonStyle(isEnabled: !busy && !choosingDay && (hasEdits || clearLegacy)))
                    .disabled(busy || choosingDay || (!hasEdits && !clearLegacy))
            }
        }
    }

    private func conflictCard(_ editor: MemberProfileEdit, _ latest: MemberProfileSnapshot) -> some View {
        let change = MemberProfileMerge.reconcile(base: editor.base, draft: editor.draft, latest: latest)
        return VStack(alignment: .leading, spacing: 9) {
            Text("網站資料有更新").font(SMKFont.heading(16))
            Text(change.overlapping.isEmpty ? "可合併兩邊不同欄位的改動。套用後請再儲存。" : "下列欄位兩邊都改過。選好要用哪一邊，再儲存。")
                .font(SMKFont.caption(13))
            ForEach(MemberProfileMerge.Field.allCases.filter { change.overlapping.contains($0) }, id: \.self) { field in
                Text("\(field.label)：我的修改 \(value(editor.draft, field))／網站 \(value(latest.profile, field))")
                    .font(SMKFont.caption(13))
            }
            Button(change.overlapping.isEmpty ? "合併到草稿" : "重疊欄位用我的修改") { edit?.keepDraftAfterReview(); banner = nil }
                .buttonStyle(HardButtonStyle(fill: SMKColor.card)).disabled(busy)
            if !change.overlapping.isEmpty {
                Button("重疊欄位用網站版本") { edit?.useServerVersion(); banner = nil }
                    .buttonStyle(HardButtonStyle(fill: SMKColor.card)).disabled(busy)
            }
        }.padding(16).hardCard(fill: SMKColor.peach)
    }

    private func value(_ profile: MemberProfileDraft, _ field: MemberProfileMerge.Field) -> String {
        switch field {
        case .gender: return profile.gender ?? "不填"
        case .birthDate: return profile.birthDate ?? "不填"
        case .occupation: return profile.occupationChoice?.title ?? "不填"
        }
    }

    private func clearPhoneDraft() {
        guard current, !busy else { return }
        do {
            try MemberProfileDraftStore.save(.init(), subject: identity.subject)
            phone = .init()
            banner = "本機舊草稿已清除，網站資料未變更。"
        } catch { banner = "目前無法清除本機舊草稿，請稍後重試。" }
    }

    private func connect() async {
        guard !busy && current else { return }
        busy = true; banner = nil
        do { try await access.connect(identity); busy = false; await refresh() }
        catch { busy = false; handle(error) }
    }

    private func refresh() async {
        guard !busy && current else { return }
        busy = true
        defer { busy = false }
        do {
            let session = try await access.session(for: identity)
            let latest = try await access.contract.getProfile(for: session)
            guard current else { return }
            if var currentEdit = edit, (hasEdits || clearLegacy || currentEdit.conflict != nil), currentEdit.base != latest {
                currentEdit.recordConflict(latest); edit = currentEdit; clearLegacy = false
            } else if !hasEdits && !clearLegacy { edit = .init(latest) }
            signInNeeded = false; mustRead = false; banner = nil
        } catch { mustRead = true; handle(error) }
    }

    private func save() async {
        guard current, !busy, !signInNeeded, !mustRead, !choosingDay, let edit, let revision = edit.revisionForSave else { return }
        busy = true; banner = nil
        defer { busy = false }
        do {
            let draft = try MemberProfileDraft.normalized(gender: edit.draft.gender ?? "", birthDate: edit.draft.birthDate, occupation: edit.draft.occupationChoice)
            let session = try await access.session(for: identity)
            let result = try await access.contract.putProfile(for: session, revision: revision, profile: draft, clearLegacyOccupation: clearLegacy)
            guard current else { return }
            self.edit = .init(result); clearLegacy = false; banner = "已儲存並同步到網站。"
        } catch MemberAccountError.profileConflict(let latest) {
            guard current else { return }
            self.edit?.recordConflict(latest); clearLegacy = false
        } catch is MemberProfileDraft.Validation {
            banner = "請檢查選填資料：性別最多 32 個字，生日不能晚於今天。"
        } catch {
            mustRead = true
            handle(error)
        }
    }

    private func handle(_ error: Error) {
        guard current else { return }
        switch error {
        case MemberNativeWire.Failure.credentialsRequired, MemberAccountError.sessionChanged:
            signInNeeded = true; banner = "請用同一個 Google 帳號驗證後再同步。"
        case MemberNativeWire.Failure.changedAccount:
            banner = "選到不同的 Google 帳號。沒有上傳資料，請選原本的帳號。"
        default: banner = "目前無法確認會員資料。你的修改還在這裡，請先重新讀取。"
        }
    }
}

private extension MemberProfileMerge.Field {
    var label: String {
        switch self { case .gender: "性別"; case .birthDate: "生日"; case .occupation: "職業" }
    }
}
