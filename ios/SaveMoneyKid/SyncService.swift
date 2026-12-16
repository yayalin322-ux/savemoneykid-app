import Foundation

// MARK: - 雲端同步(預留):等網站端同步 API 上線後接上。
// 同步 API v1 契約(已回報,網站端實作後 App 直接接):
//   登入交換:POST /api/auth/google  body {idToken} → 200 {sessionToken, user:{id,email,name}}
//     sessionToken 存 Keychain;之後所有同步請求帶 Authorization: Bearer <sessionToken>。
//   集合同步(記帳 ledger、購物車 cart、設定 preferences;last-write-wins 全文件):
//     GET /api/sync/{collection} → 200 {data, revision} | 404 還沒有資料
//     PUT /api/sync/{collection} body {data, baseRevision} → 200 {revision};409 = 版本衝突,App 重新 GET 再合併重送
//   推薦演算法資料由伺服器從同步的帳目推導,App 不另外上傳。
// 隱私:同步前須在 App 內明確告知哪些資料上雲,使用者登入且開啟同步才開始上傳。

enum SyncService {
    /// 網站端尚未上線;此旗標打開前,App 不上傳任何資料。
    static let enabled = false
}
