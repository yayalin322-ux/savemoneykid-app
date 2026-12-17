# 會員功能 Release 候選：v0.6.8（43）

這版包含 Google 原生會員驗證、三項選填基本資料（性別、生日、職業）及 30 天自助刪帳號申請／取消，也新增設定分類及返回 App 的 15 分鐘解鎖緩衝。不同步記帳、購物車、推薦偏好、發票或使用習慣。沒按儲存，舊手機草稿不會自動上傳。版號不代表已發行。

- SDK 固定 GoogleSignIn-iOS 9.2.0，需支援 Swift 6 的 Xcode。App 識別碼維持 `tw.savemoneykid.app`。不變更正式站既有 OAuth 客戶端，也不啟用登入型問題回報。
- 只有 **Release** 會和正式網站交換會員登入憑證及讀寫會員 API。預設的 Debug 仍顯示本機草稿和停用的刪帳入口。從 Xcode 本機安裝 Release：**Product → Scheme → Edit Scheme → Run → Build Configuration → Release**。接上 iPhone，保持先前的簽名 Team，選 SaveMoneyKid 執行；不要刪掉手機原 App 或任意改識別碼。
- App 實作與 API 測試已覆蓋短效 bearer、同帳號、revision 衝突和刪除申請條件。Xcode 編譯、簽名、實機取得 Google token 的 aud／azp 和 App ↔ 正式網站同步實跑，是不同的驗證，須依實測結果回報。若 Google token 不符，不放寬伺服器白名單。不要拿正式會員測刪帳號。

- **設定 → 帳號** 可查看基本資料及刪除帳號入口。**設定 → 隱私與安全** 管理 Face ID 或 App 密碼。已解鎖後離開 App 超過 15 分鐘再回來才會上鎖；整個結束後重開仍會鎖，小工具不受影響。
