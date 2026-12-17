# iPhone 會員登入測試（開發版）

這版是測試分支。可以先確認這支手機的 Google 登入驗證，正式網站的 App 同步仍是關閉的。測試不會上傳基本資料、不會提出刪帳號，也不會動手機上的帳本。

1. 在 GitHub 切到 `prep/member-native-integration`，選 **Code → Download ZIP**。解壓縮，用 Mac 的 Xcode 打開 `ios/SaveMoneyKid.xcodeproj`。用目前版本的 Xcode（至少要支援 Swift 6；建議用先前安裝這個 App 的新版 Xcode）。等 GoogleSignIn 9.2.0 載入完成。
2. 在 **Signing & Capabilities** 選你之前安裝這個 App 所用的同一個 Team。保持 App 識別碼為 `tw.savemoneykid.app`；不要為了簽名自行改 ID 或刪除舊 App，避免影響 Google 登入或本機帳本。如果跳出簽名錯誤，先截錯誤訊息，不要貼憑證或密碼。
3. 接上並解鎖 iPhone。在 Xcode 上方選 **SaveMoneyKid** 和你的 iPhone，按 ▶。如 iPhone 請你開啟開發者模式，照手機提示操作後再按 ▶。
4. App 內到 **設定 → 偏好設定 → 帳號**，用 Google 登入。點「測試 Google 登入」，在彈窗選同一個帳號。只回報最後五項的「通過／不通過」，不要傳 email、憑證、token 或 Google 選帳號畫面。

五個欄位通過只是確認手機端送出的格式；不是已同步。私密測試站就緒後才測兩邊互相讀寫。請不要用正式會員測刪帳號。

之後若收到新的私密測試版，只有該版指定的測試站可以收到 `X-SMK-Test-Access`。存取碼只在 App 內的「私密測試站」保密欄位輸入，別在聊天室貼出，也不要把它寫入原始碼或截圖。現在這版未設定測試站，不會顯示該欄位。
