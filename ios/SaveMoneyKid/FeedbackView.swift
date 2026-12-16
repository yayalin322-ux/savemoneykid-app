import SwiftUI
import UIKit
import Security

// MARK: - 問題回報:分類＋描述 POST 到網站 API;receiptToken 存 Keychain,之後 App 內讀回覆
// API 契約(問題回報 API v1,正式站 https://savemoneykid.yayalin.com):
//   POST /api/feedback  帶 Idempotency-Key(每筆草稿一個 UUID,重試沿用)
//   body {content, category(bug/feedback/other), appVersion, platform(ios), clientTime}
//   ※ 不送 email:登入的帳號改走短效回報會話(下方 session/google),伺服器自己認信箱。
//   有有效回報會話時加 Authorization: Bearer <sessionToken>;匿名不加。
//   401 invalid_feedback_session = 會話過期/無效,未寫入;刷新一次後用同 key 同草稿重試。
//   POST /api/feedback/session/google {idToken} → {sessionToken, expiresIn:600, emailEligible}
//   GET  /api/feedback/{id} 帶 Authorization: Bearer <receiptToken> → {id, status(new/replied), replies[]}
//   錯誤一律 {error:{code,message}};404 = 尚未開放或收據無效

/// 一筆送出的回報(receiptToken 只存 Keychain)。
struct StoredReport: Codable, Identifiable {
    let id: String
    let receiptToken: String
    let category: String
    let preview: String
    let createdAt: String
}

/// receiptToken 與回報清單存 Keychain,不進 UserDefaults。
enum ReportVault {
    private static let service = "tw.savemoneykid.app.reports"
    private static let account = "appReports"

    static func load() -> [StoredReport] {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true
        ]
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data,
              let reports = try? JSONDecoder().decode([StoredReport].self, from: data) else { return [] }
        return reports
    }

    static func save(_ reports: [StoredReport]) {
        guard let data = try? JSONEncoder().encode(reports) else { return }
        let base: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(base as CFDictionary)
        var insert = base
        insert[kSecValueData as String] = data
        SecItemAdd(insert as CFDictionary, nil)
    }

    static func append(_ report: StoredReport) {
        var all = load()
        all.insert(report, at: 0)
        save(all)
    }
}

enum FeedbackError: Error { case notReady, failed, invalidSession, invalidGoogleToken, rateLimited, unavailable }

/// 回報會話(短效):綁非 email 的登入識別(google:<sub>),登出或換帳號即失效。
/// 整包(含 token)只存 Keychain;不是收據,不能讀回報;任何分支都不記錄 token。
struct FeedbackSession: Codable {
    let token: String
    let expiry: Date
    let emailEligible: Bool
    /// 非 email 的帳號識別,例如 "google:<sub>"。
    let accountKey: String
}

enum FeedbackSessionVault {
    private static let service = "tw.savemoneykid.app.feedback"
    private static let account = "session.v1"

    static func current(for accountKey: String) -> FeedbackSession? {
        guard let raw = TokenVault.load(service: service, account: account),
              let data = raw.data(using: .utf8),
              let session = try? JSONDecoder().decode(FeedbackSession.self, from: data),
              session.expiry > .now, session.accountKey == accountKey else { return nil }
        return session
    }

    static func save(_ session: FeedbackSession) {
        guard let data = try? JSONEncoder().encode(session),
              let raw = String(data: data, encoding: .utf8) else { return }
        TokenVault.save(raw, service: service, account: account)
    }

    static func clear() { TokenVault.clear(service: service, account: account) }
}

enum FeedbackService {
    static let base = "https://savemoneykid.yayalin.com/api/feedback"

    /// 介面分類對到 API 的三種值。
    static let categoryMap: [String: String] = [
        "功能異常": "bug", "畫面顯示": "bug", "記帳問題": "bug", "優惠商品": "bug",
        "功能建議": "feedback", "其他": "other"
    ]

    struct CreateResponse: Decodable {
        let id: String?
        let createdAt: String?
        let receiptToken: String?
    }

    /// 回報會話路由尚未在正式站部署:false 時完全不嚐試換會話,一律匿名送出。
    /// 後端部署並實機驗證後才改成 true。
    static let googleSessionEnabled = false

    private struct APIErrorBody: Decodable {
        struct Detail: Decodable { let code: String?; let message: String? }
        let error: Detail?
    }

    private static func errorCode(_ data: Data) -> String? {
        (try? JSONDecoder().decode(APIErrorBody.self, from: data))?.error?.code
    }

    struct SessionResponse: Decodable {
        let sessionToken: String?
        let expiresIn: Int?
        let emailEligible: Bool?
    }

    /// 用 Google ID token 換短效回報會話。401 可刷新 token 重試一次;429 尊重 Retry-After;503 改匿名。
    static func exchangeGoogleSession(idToken: String) async throws -> SessionResponse {
        var request = URLRequest(url: URL(string: "\(base)/session/google")!)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: ["idToken": idToken])
        request.timeoutInterval = 20
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw FeedbackError.failed }
        switch http.statusCode {
        case 200:
            guard let decoded = try? JSONDecoder().decode(SessionResponse.self, from: data),
                  decoded.sessionToken != nil else { throw FeedbackError.failed }
            return decoded
        case 401: throw FeedbackError.invalidGoogleToken
        case 404, 501: throw FeedbackError.notReady
        case 429: throw FeedbackError.rateLimited
        case 503: throw FeedbackError.unavailable
        default: throw FeedbackError.failed
        }
    }

    /// 送出回報。idempotencyKey 由表單在建立草稿時產生,重試沿用同一個。
    /// 不送 email;有有效回報會話時帶 Authorization Bearer,匿名不帶。
    static func send(category: String, message: String, idempotencyKey: String, sessionToken: String? = nil) async throws -> StoredReport {
        let payload: [String: String] = [
            "content": String(message.trimmingCharacters(in: .whitespacesAndNewlines).prefix(2000)),
            "category": categoryMap[category] ?? "other",
            "appVersion": Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "unknown",
            "platform": "ios",
            "clientTime": ISO8601DateFormatter().string(from: .now)
        ]
        var request = URLRequest(url: URL(string: base)!)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(idempotencyKey, forHTTPHeaderField: "Idempotency-Key")
        if let sessionToken { request.setValue("Bearer \(sessionToken)", forHTTPHeaderField: "Authorization") }
        request.httpBody = try JSONSerialization.data(withJSONObject: payload)
        request.timeoutInterval = 20
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw FeedbackError.failed }
        if http.statusCode == 404 || http.statusCode == 501 { throw FeedbackError.notReady }
        if http.statusCode == 401 {
            throw errorCode(data) == "invalid_feedback_session" ? FeedbackError.invalidSession : FeedbackError.failed
        }
        // 200 = 同 key 同內容的成功重試;201 = 新建立
        guard http.statusCode == 201 || http.statusCode == 200,
              let created = try? JSONDecoder().decode(CreateResponse.self, from: data),
              let id = created.id, let token = created.receiptToken else { throw FeedbackError.failed }
        return StoredReport(id: id, receiptToken: token, category: category,
                            preview: String(message.prefix(60)),
                            createdAt: created.createdAt ?? ISO8601DateFormatter().string(from: .now))
    }

    struct ReportStatus: Decodable {
        struct Reply: Decodable {
            let id: String?
            let content: String?
            let createdAt: String?
        }
        let id: String?
        let createdAt: String?
        let status: String?          // new 未回覆 / replied 已回覆
        let replies: [Reply]?
        var replyBody: String? {
            replies?.compactMap { $0.content }.first
        }
    }

    /// 讀自己那筆的回覆;網站還沒回時 reply 是空。
    static func fetchStatus(_ report: StoredReport) async throws -> ReportStatus {
        var request = URLRequest(url: URL(string: "\(base)/\(report.id)")!)
        request.setValue("Bearer \(report.receiptToken)", forHTTPHeaderField: "Authorization")
        request.timeoutInterval = 20
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw FeedbackError.failed }
        if http.statusCode == 404 || http.statusCode == 501 { throw FeedbackError.notReady }
        guard (200...299).contains(http.statusCode),
              let status = try? JSONDecoder().decode(ReportStatus.self, from: data) else { throw FeedbackError.failed }
        return status
    }
}

// MARK: 回報表單 + 我的回報
struct FeedbackView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var auth: AuthManager
    @State private var category = "功能異常"
    @State private var message = ""
    @State private var sending = false
    @State private var result: (ok: Bool, text: String)?
    @State private var reports: [StoredReport] = []
    @State private var replies: [String: String] = [:]   // reportID → 回覆內容
    @State private var loadingID: String?
    /// 每筆草稿一個 UUID;送出成功才換新(重試沿用同一個)。
    @State private var draftKey = UUID().uuidString
    /// 登入/會話相關提示(例如信箱不符合通知資格、會話暫時不可用)。
    @State private var sessionNotice: String?
    /// 會話驗證失敗時提供「匿名送出(不寄信)」。
    @State private var offerAnonymous = false
    private let categories = ["功能異常", "畫面顯示", "記帳問題", "優惠商品", "功能建議", "其他"]

    private var canSend: Bool {
        message.trimmingCharacters(in: .whitespacesAndNewlines).count >= 5 && !sending
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("哪一類問題？").font(SMKFont.heading(16))
                    Picker("分類", selection: $category) {
                        ForEach(categories, id: \.self) { Text($0).tag($0) }
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                    .accessibilityLabel("問題分類")
                    Text("描述一下").font(SMKFont.heading(16))
                    TextEditor(text: $message)
                        .frame(minHeight: 140)
                        .padding(8)
                        .background(SMKColor.card, in: RoundedRectangle(cornerRadius: 10))
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(SMKColor.ink, lineWidth: 1.5))
                        .accessibilityLabel("問題描述")
                    Text("請勿填入密碼、驗證碼或其他敏感資料。會附上 App 版本和平台方便排查，不會附帳目或個人資料。回覆顯示在下方「我的回報」。")
                        .font(SMKFont.caption()).foregroundStyle(SMKColor.inkMuted)
                    if FeedbackService.googleSessionEnabled, auth.profile?.provider == "google" {
                        Text("已登入 Google：網站驗證帳號後，受理和回覆會寄信通知；App 不會把你的信箱寫進回報。")
                            .font(SMKFont.caption()).foregroundStyle(SMKColor.inkMuted)
                    }
                }
                .padding(14).hardCard()
                Button(sending ? "傳送中…" : "送出回報") { Task { await send() } }
                    .buttonStyle(HardButtonStyle(isEnabled: canSend))
                    .disabled(!canSend)
                if let sessionNotice {
                    Text(sessionNotice).font(SMKFont.caption()).foregroundStyle(SMKColor.inkMuted)
                }
                if offerAnonymous {
                    Button("匿名送出（不寄信）") { Task { await send(anonymous: true) } }
                        .buttonStyle(HardButtonStyle(fill: SMKColor.card, isEnabled: canSend))
                        .disabled(!canSend)
                }
                if let result {
                    Text(result.text)
                        .font(SMKFont.body(14, weight: .semibold))
                        .foregroundStyle(result.ok ? SMKColor.ink : SMKColor.coral)
                        .transition(.opacity)
                }
                if !reports.isEmpty {
                    Text("我的回報").font(SMKFont.heading(17))
                    ForEach(reports) { report in
                        reportRow(report)
                    }
                }
            }
            .foregroundStyle(SMKColor.ink).padding(16)
        }
        .background(SMKColor.paper.ignoresSafeArea())
        .navigationTitle("問題回報").navigationBarTitleDisplayMode(.inline)
        .catalogShortcuts()
        .onAppear { reports = ReportVault.load() }
    }

    private func reportRow(_ report: StoredReport) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(report.category).font(SMKFont.body(14, weight: .bold))
                Spacer()
                Text(String(report.createdAt.prefix(10))).font(SMKFont.caption()).foregroundStyle(SMKColor.inkMuted)
            }
            Text(report.preview).font(SMKFont.caption(13)).foregroundStyle(SMKColor.inkMuted).lineLimit(2)
            if let reply = replies[report.id] {
                Text(reply.isEmpty ? "還沒有回覆，處理中。" : reply)
                    .font(SMKFont.body(14))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(10)
                    .background(SMKColor.peach, in: RoundedRectangle(cornerRadius: 10))
            } else {
                Button {
                    Task { await loadReply(report) }
                } label: {
                    Text(loadingID == report.id ? "讀取中…" : "查看回覆")
                        .font(SMKFont.body(14, weight: .semibold))
                        .frame(minHeight: 44)
                }
                .buttonStyle(.plain).foregroundStyle(SMKColor.coral)
                .disabled(loadingID != nil)
            }
        }
        .padding(12).hardCard()
    }

    private func send(anonymous: Bool = false) async {
        sending = true
        defer { sending = false }
        offerAnonymous = false
        // 已登入 Google 且會話功能開啟時帶回報會話;匿名或 Apple 登入不帶。
        var session: FeedbackSession?
        if FeedbackService.googleSessionEnabled, !anonymous,
           let profile = auth.profile, profile.provider == "google" {
            session = await ensureGoogleSession(profile: profile)
            if session == nil {
                // 畫面已承諾登入會寄信:不靜默降級匿名,讓她選。
                offerAnonymous = true
                sessionNotice = "登入驗證暫時用不了，這筆還沒送出。可以匿名送出（不寄信），或稍後再試。"
                return
            }
        }
        do {
            let report = try await FeedbackService.send(category: category, message: message,
                                                        idempotencyKey: draftKey,
                                                        sessionToken: session?.token)
            succeed(report, withSession: session != nil)
        } catch FeedbackError.invalidSession {
            // 會話過期/無效(未寫入):重換一次,用同 key 同草稿重試;再不行讓她選匿名。
            FeedbackSessionVault.clear()
            var retried = false
            if FeedbackService.googleSessionEnabled,
               let profile = auth.profile, profile.provider == "google",
               let refreshed = await ensureGoogleSession(profile: profile) {
                if let report = try? await FeedbackService.send(category: category, message: message,
                                                                idempotencyKey: draftKey,
                                                                sessionToken: refreshed.token) {
                    retried = true
                    succeed(report, withSession: true)
                }
            }
            if !retried {
                offerAnonymous = true
                sessionNotice = "登入驗證過期了。可以匿名送出（不寄信），或重新登入後再試。"
            }
        } catch FeedbackError.notReady {
            withAnimation(.springIfEnabled) {
                result = (false, "回報系統即將開放，晚點再試一次。")
            }
        } catch {
            withAnimation(.springIfEnabled) {
                result = (false, "沒有送出去，請檢查網路後再試一次。")
            }
        }
    }

    private func succeed(_ report: StoredReport, withSession: Bool) {
        ReportVault.append(report)
        reports = ReportVault.load()
        draftKey = UUID().uuidString
        withAnimation(.springIfEnabled) {
            result = (true, withSession
                      ? "已送出，謝謝你！受理和回覆會寄信通知，下方「我的回報」也看得到。"
                      : "已送出，謝謝你！回覆會出現在下方「我的回報」。")
        }
        message = ""
    }

    /// 取有效回報會話:先用還沒過期的,沒有就用新鮮 Google ID token 換;401 換一次再試。
    /// 回 nil 表示拿不到會話,由呼叫方決定要不要匿名(不自動降級)。
    private func ensureGoogleSession(profile: AuthManager.Profile) async -> FeedbackSession? {
        let accountKey = "google:\(profile.sub)"
        if let existing = FeedbackSessionVault.current(for: accountKey) { return existing }
        for _ in 0..<2 {
            guard let idToken = await auth.freshGoogleIDToken() else { break }
            do {
                let exchanged = try await FeedbackService.exchangeGoogleSession(idToken: idToken)
                guard let token = exchanged.sessionToken else { return nil }
                let session = FeedbackSession(token: token,
                                              expiry: .now.addingTimeInterval(TimeInterval(exchanged.expiresIn ?? 600)),
                                              emailEligible: exchanged.emailEligible ?? false,
                                              accountKey: accountKey)
                FeedbackSessionVault.save(session)
                if !session.emailEligible {
                    sessionNotice = "這個帳號的信箱不符合通知資格，仍可用「我的回報」的收據查看回覆。"
                }
                return session
            } catch FeedbackError.invalidGoogleToken {
                continue // token 無效/過期:刷新後再試一次
            } catch {
                break // 429/503/其他:回 nil 交給呼叫方處理
            }
        }
        return nil
    }

    private func loadReply(_ report: StoredReport) async {
        loadingID = report.id
        defer { loadingID = nil }
        do {
            let status = try await FeedbackService.fetchStatus(report)
            replies[report.id] = status.replyBody ?? ""
        } catch FeedbackError.notReady {
            replies[report.id] = ""
        } catch {
            result = (false, "讀不到回覆，請檢查網路後再試。")
        }
    }
}
