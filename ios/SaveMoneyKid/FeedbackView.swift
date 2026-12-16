import SwiftUI
import UIKit
import Security

// MARK: - 問題回報:分類＋描述 POST 到網站 API;receiptToken 存 Keychain,之後 App 內讀回覆
// API 契約(問題回報 API v1,正式站 https://savemoneykid.yayalin.com):
//   POST https://savemoneykid.yayalin.com/api/feedback  帶 Idempotency-Key(每筆草稿一個 UUID,重試沿用)
//   body {content, category(bug/feedback/other), appVersion, platform(ios), clientTime, email(選填,登入時附上,收受理與回覆通知信)} → 201 {id, createdAt, receiptToken}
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

enum FeedbackError: Error { case notReady, failed }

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

    /// 送出回報。idempotencyKey 由表單在建立草稿時產生,重試沿用同一個。
    /// email 選填:使用者已登入時附上,網站用來寄受理與回覆通知信。
    static func send(category: String, message: String, idempotencyKey: String, email: String? = nil) async throws -> StoredReport {
        var payload: [String: String] = [
            "content": String(message.trimmingCharacters(in: .whitespacesAndNewlines).prefix(2000)),
            "category": categoryMap[category] ?? "other",
            "appVersion": Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "unknown",
            "platform": "ios",
            "clientTime": ISO8601DateFormatter().string(from: .now)
        ]
        let trimmedEmail = email?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !trimmedEmail.isEmpty { payload["email"] = trimmedEmail }
        var request = URLRequest(url: URL(string: base)!)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(idempotencyKey, forHTTPHeaderField: "Idempotency-Key")
        request.httpBody = try JSONSerialization.data(withJSONObject: payload)
        request.timeoutInterval = 20
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw FeedbackError.failed }
        if http.statusCode == 404 || http.statusCode == 501 { throw FeedbackError.notReady }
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
                    if let email = auth.profile?.email, !email.isEmpty {
                        Text("已登入：會附上 \(email)，受理和回覆也會寄到這個信箱。")
                            .font(SMKFont.caption()).foregroundStyle(SMKColor.inkMuted)
                    }
                }
                .padding(14).hardCard()
                Button(sending ? "傳送中…" : "送出回報") { Task { await send() } }
                    .buttonStyle(HardButtonStyle(isEnabled: canSend))
                    .disabled(!canSend)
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

    private func send() async {
        sending = true
        defer { sending = false }
        do {
            let report = try await FeedbackService.send(category: category, message: message,
                                                        idempotencyKey: draftKey,
                                                        email: auth.profile?.email)
            ReportVault.append(report)
            reports = ReportVault.load()
            draftKey = UUID().uuidString
            withAnimation(.springIfEnabled) {
                result = (true, "已送出，謝謝你！回覆會出現在下方「我的回報」。")
            }
            message = ""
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
