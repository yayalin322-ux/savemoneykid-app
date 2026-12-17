import SwiftUI

// MARK: - 隱私權政策與服務條款（離線範本，內容待開發者確認）
enum LegalText {
    static let privacy = """
    【範本待確認】本文件為離線範本，尚未經開發者或法律專業確認，正式上線前請逐條核對。

    一、留在手機上的資料
    你在「省錢屁孩日記」輸入的記帳紀錄、偏好設定、到價提醒目標、手機載具條碼，以及小工具使用的照片，全部只儲存在這支手機裡，不會上傳到任何伺服器。
    掃描紙本發票時，App 只在手機上讀取 QR Code。未確認的掃描不會寫入帳本，不另存影像或原始條碼內容；確認後才保留記帳資料及防止同張發票重複入帳所需的識別資料。

    二、連網做了什麼
    App 會每小時向開發者的商品伺服器（deals.yayalin.com）下載公開的商品目錄（名稱、價格、圖片網址、購買連結、近 30 天價格）。這是純讀取的下載請求，不會上傳你的任何資料，也不需要帳號。商品圖片由酷澎的圖片伺服器（coupangcdn.com）提供，載入圖片時酷澎可能記錄一般的連線紀錄。

    三、App 與小工具之間的共享
    為了讓主畫面小工具顯示載具條碼與你選的外觀，App 會透過 iOS 的 App Group 容器，把載具條碼、外觀選擇與照片分享給同一支手機上的小工具。這些資料受 iOS 資料保護，不會離開你的裝置。

    四、前往酷澎購買
    點「購買」會開啟酷澎的商品頁（分潤連結）。酷澎是獨立的第三方服務，你在酷澎的行為適用酷澎自己的隱私權政策，本 App 無法掌握也不會經手。

    五、通知
    到價提醒只使用手機本機通知，不使用簡訊或電子郵件。通知權限會在你第一次儲存提醒時詢問，可隨時在系統設定關閉。

    六、不追蹤、不廣告
    App 本身不包含追蹤、分析或廣告套件。

    七、刪除資料
    你可以隨時在 App 內清除個別資料；刪除 App 會一併移除所有本機資料（含小工具共享容器）。

    八、會員帳號與網站同步
    會員功能為選用。使用 Google 登入並通過驗證後，可以選填性別、生日、職業；按下儲存後會送到會員服務，供同一個 Google 帳號的網站與 App 讀取，後台也可看到。沒有按儲存，以前留在這支手機的草稿不會自動上傳。記帳、購物車、推薦偏好、發票和使用習慣不會用會員同步送到網站。
    登入驗證使用 Google 帳號與短效登入憑證，不讀取 Google 信箱內容或聯絡人。你可以在會員設定提出刪除申請，並在系統顯示的 30 天期限內取消。到期會停用帳號並移除正式會員資料、已儲存的網站偏好及登入狀態；不會刪除 Google 帳號、手機的帳本或其他本機資料。服務商的備份保留方式請見網站隱私權政策。

    九、網站隱私權政策與聯絡
    savemoneykid.yayalin.com/privacy
    hello@savemoneykid.tw
    """

    static let terms = """
    【範本待確認】本文件為離線範本，尚未經開發者或法律專業確認，正式上線前請逐條核對。

    一、商品與價格資料
    App 顯示的商品、價格與近 30 天走勢來自開發者的商品伺服器，每小時同步一次。價格可能與酷澎頁面有時間差，實際售價、庫存與優惠一律以酷澎頁面為準。因資料延遲或錯誤造成的差異，開發者不負賠償責任。

    二、分潤連結揭露
    App 內的「購買」按鈕會開啟酷澎商品頁，連結為分潤（affiliate）連結：你透過連結購買時，開發者可能獲得酷澎的回饋，不影響你的購買價格。

    三、到價提醒
    到價提醒依每小時同步的價格判斷，僅在本機發通知。價格同步可能延遲，提醒不保證即時；App 長時間未開啟時，檢查會延後到下次開啟。

    四、手機載具
    載具條碼是財政部電子發票共通性載具，請自行與財政部核對條碼內容。開啟主畫面小工具顯示前，App 會提醒你：看得到你手機主畫面的人也能看到條碼。

    五、免責聲明
    本 App 依現狀提供。在法律允許的範圍內，因使用本 App 造成的直接或間接損失，開發者不負賠償責任。

    六、條款變更
    條款或隱私權政策更新時，會在 App 內公告；繼續使用即視為同意更新後的內容。
    """
}

struct LegalDocumentView: View {
    let title: String
    let text: String

    var body: some View {
        ScrollView {
            Text(text)
                .font(SMKFont.body(14))
                .foregroundStyle(SMKColor.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
        }
        .background(SMKColor.paper.ignoresSafeArea())
        .navigationTitle(title).navigationBarTitleDisplayMode(.inline)
        .catalogShortcuts()
    }
}

// 首次開啟必看，按「我已了解」才進入；結果只存在本機。
struct LegalGateView: View {
    var onAccept: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("開始之前")
                        .font(SMKFont.title(26)).foregroundStyle(SMKColor.ink)
                    Text("請先閱讀隱私權政策與服務條款。記帳資料留在這支手機。若開啟 Google 會員功能，只有你選擇儲存的基本資料會和網站同步。")
                        .font(SMKFont.body(14)).foregroundStyle(SMKColor.inkMuted)
                    section("隱私權政策", text: LegalText.privacy)
                    section("服務條款", text: LegalText.terms)
                }
                .padding(16)
            }
            Button("我已了解", action: onAccept)
                .buttonStyle(HardButtonStyle())
                .padding(.horizontal, 20).padding(.vertical, 14)
                .background(SMKColor.paper)
        }
        .background(SMKColor.paper.ignoresSafeArea())
    }

    private func section(_ title: String, text: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(SMKFont.heading(17)).foregroundStyle(SMKColor.ink)
            Text(text).font(SMKFont.body(13)).foregroundStyle(SMKColor.ink)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14).hardCard()
    }
}
