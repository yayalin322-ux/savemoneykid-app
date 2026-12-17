import SwiftUI
import CryptoKit

/// A draft belongs to one Google subject on this device. No cookies, access tokens or network requests.
private enum MemberProfileDraftStore {
    private static func location(subject: String) throws -> URL {
        let digest = SHA256.hash(data: Data("google:\(subject)".utf8))
        let key = digest.map { String(format: "%02x", $0) }.joined()
        let support = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                                  appropriateFor: nil, create: true)
        return support.appendingPathComponent("MemberProfileDrafts", isDirectory: true)
            .appendingPathComponent(key + ".json")
    }

    static func load(subject: String) throws -> MemberProfileDraft {
        do { return try JSONDecoder().decode(MemberProfileDraft.self, from: Data(contentsOf: location(subject: subject))) }
        catch let error as CocoaError where error.code == .fileReadNoSuchFile { return MemberProfileDraft() }
    }

    static func save(_ draft: MemberProfileDraft, subject: String) throws {
        let url = try location(subject: subject)
        if draft == MemberProfileDraft() {
            do { try FileManager.default.removeItem(at: url) }
            catch let error as CocoaError where error.code == .fileNoSuchFile { }
            return
        }
        var folder = url.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try folder.setResourceValues(values)
        try JSONEncoder().encode(draft).write(to: url, options: [.atomic, .completeFileProtection])
    }
}

@MainActor
struct MemberProfileDraftView: View {
    @EnvironmentObject private var auth: AuthManager

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let profile = auth.profile, profile.provider == "google", !profile.sub.isEmpty {
                    ProfileForm(subject: profile.sub).id(profile.sub)
                } else {
                    VStack(alignment: .leading, spacing: 10) {
                        Label("先在 App 登入 Google", systemImage: "person.crop.circle").font(SMKFont.heading())
                        Text("回到帳號設定登入後，就能填寫這支手機上的基本資料草稿。")
                            .font(SMKFont.body(15)).foregroundStyle(SMKColor.inkMuted)
                    }
                    .padding(16).hardCard()
                }
            }
            .foregroundStyle(SMKColor.ink)
            .padding(16).padding(.bottom, 24)
        }
        .background(SMKColor.paper.ignoresSafeArea())
    }
}

@MainActor
private struct ProfileForm: View {
    let subject: String
    @EnvironmentObject private var auth: AuthManager
    @State private var gender = ""
    @State private var occupation: MemberOccupation?
    @State private var savedDraft = MemberProfileDraft()
    @State private var clearLegacyOccupation = false
    @State private var birthday: String?
    @State private var dayCandidate = Date.now
    @State private var choosingDate = false
    @State private var loaded = false
    @State private var error = false
    @State private var status: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 8) {
                Label("選填 · 只存這支手機", systemImage: "lock.shield").font(SMKFont.heading(16))
                Text("這是草稿，目前網站與後台看不到。日後若開啟會員同步，你選擇同步的性別、生日、職業會讓後台看到；不會上傳使用習慣。")
                    .font(SMKFont.caption(13)).foregroundStyle(SMKColor.inkMuted)
            }
            .padding(16).hardCard(fill: SMKColor.peach)
            VStack(alignment: .leading, spacing: 12) {
                Text("性別").font(SMKFont.heading(16))
                TextField("自行填寫，或留空", text: $gender).textFieldStyle(.roundedBorder)
                Divider()
                Text("生日").font(SMKFont.heading(16))
                Button(birthday ?? "選擇生日") {
                    dayCandidate = birthday.flatMap { MemberProfileDraft.date(for: $0) } ?? .now
                    choosingDate.toggle()
                }
                .font(SMKFont.body(15, weight: .semibold)).foregroundStyle(SMKColor.coral).frame(minHeight: 44)
                if choosingDate {
                    DatePicker("生日", selection: $dayCandidate,
                               in: (MemberProfileDraft.date(for: "1900-01-01") ?? .distantPast)...Date.now,
                               displayedComponents: .date)
                        .environment(\.calendar, MemberProfileDraft.taipeiCalendar)
                        .environment(\.timeZone, MemberProfileDraft.taipeiCalendar.timeZone)
                    Button("使用這個日期") { birthday = MemberProfileDraft.dayString(dayCandidate); choosingDate = false }
                        .buttonStyle(HardButtonStyle(fill: SMKColor.card))
                }
                if birthday != nil {
                    Button("清空生日") { birthday = nil; choosingDate = false }
                        .font(SMKFont.caption(13)).foregroundStyle(SMKColor.coral).frame(minHeight: 44)
                }
                Divider()
                Picker(selection: $occupation) {
                    Text("不填").tag(nil as MemberOccupation?)
                    ForEach(MemberOccupation.allCases) { choice in
                        Text(choice.title).tag(Optional(choice))
                    }
                } label: {
                    Text("職業").font(SMKFont.heading(16))
                }
                .pickerStyle(.menu)
                .tint(SMKColor.coral)
                .frame(minHeight: 44)
                .onChange(of: occupation) { _, _ in clearLegacyOccupation = false }
                if savedDraft.occupationNeedsReview && occupation == nil {
                    Text(clearLegacyOccupation ? "儲存後會清除舊職業。" : "這支手機有舊格式的職業。你可以改選新項目，或保留原值。")
                        .font(SMKFont.caption(13)).foregroundStyle(SMKColor.inkMuted)
                    Button(clearLegacyOccupation ? "保留舊職業" : "清除舊職業") { clearLegacyOccupation.toggle() }
                        .font(SMKFont.caption(13)).foregroundStyle(SMKColor.coral).frame(minHeight: 44)
                }
            }
            .padding(16).hardCard().disabled(!loaded)
            if let status { Text(status).font(SMKFont.caption(13)).foregroundStyle(error ? SMKColor.coral : SMKColor.inkMuted) }
            Button("儲存本機草稿", action: save)
                .buttonStyle(HardButtonStyle(isEnabled: loaded && !choosingDate, enabledInk: SMKColor.onYellow))
                .disabled(!loaded || choosingDate)
        }
        .task { load() }
    }

    private var isCurrentGoogleAccount: Bool { auth.profile?.provider == "google" && auth.profile?.sub == subject }

    private func load() {
        guard isCurrentGoogleAccount else { return }
        do {
            let draft = try MemberProfileDraftStore.load(subject: subject)
            savedDraft = draft; clearLegacyOccupation = false
            gender = draft.gender ?? ""; birthday = draft.birthDate; occupation = draft.occupationChoice
            error = false; status = nil; loaded = true
        } catch {
            error = true; status = "讀取本機草稿失敗，請重新開啟此頁。"
        }
    }

    private func save() {
        guard isCurrentGoogleAccount, loaded, !choosingDate else { return }
        error = true
        do {
            let draft = try MemberProfileDraft.normalized(gender: gender, birthDate: birthday, occupation: occupation)
                .preservingLocalOccupation(from: savedDraft, clearLegacy: clearLegacyOccupation)
            try MemberProfileDraftStore.save(draft, subject: subject)
            savedDraft = draft; clearLegacyOccupation = false
            error = false
            status = draft == MemberProfileDraft() ? "本機草稿已清空。" : "已儲存在手機，沒有上傳。"
        } catch MemberProfileDraft.Validation.gender { status = "性別最多 32 字，請用單行文字。" }
        catch MemberProfileDraft.Validation.occupation { status = "請從清單選擇職業，或選「不填」。" }
        catch MemberProfileDraft.Validation.birthDate { status = "請確認生日有效且不是未來日期。" }
        catch { status = "沒有存成功，請再試一次。" }
    }
}
