import SwiftUI
import AuthenticationServices

// MARK: - 設定:分區為 帳號 / 通知 / 外觀與動畫 / 記帳 / 首頁與偏好 / 聯絡支持 / 關於;問答答案隨時可改
struct SettingsView: View {
    @Binding var prefs: UserPreferences
    @AppStorage("smk.onboardingDone") private var onboardingDone = true
    @AppStorage(AppearanceMode.storageKey) private var appearanceRaw = AppearanceMode.system.rawValue
    @Environment(\.memberScreenAccess) private var memberScreenAccess
    @EnvironmentObject private var auth: AuthManager
    @EnvironmentObject private var appLock: AppLockController
    @State private var showAppPasscodeSetup = false

    var body: some View {
        ZStack {
            SMKColor.paper.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text("設定")
                        .font(SMKFont.title(26))
                        .foregroundStyle(SMKColor.ink)

                    section("帳號") { accountCard }
                    section("通知") { notificationsCard }
                    section("外觀與動畫") { appearanceCard }
                    section("隱私") { appLockCard }
                    section("記帳") { expenseCard }
                    section("首頁與偏好") {
                        VStack(alignment: .leading, spacing: 14) {
                            goalCard
                            categoryCard
                            budgetCard
                            browseCard
                            resetButton
                        }
                    }
                    section("聯絡支持") { supportCard }
                    section("關於") { aboutCard }
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 32)
            }
        }
    }

    /// 分區標題 + 內容,讓設定分群更清楚。
    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(SMKFont.heading(15))
                .foregroundStyle(SMKColor.inkMuted)
                .padding(.leading, 4)
            content()
        }
    }

    // MARK: 帳號
    private var accountCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let profile = auth.profile {
                Label(profile.name.isEmpty ? profile.email : "\(profile.name)（\(profile.email)）",
                      systemImage: "person.crop.circle.fill")
                    .font(SMKFont.body(15, weight: .bold))
                Text(memberScreenAccess == nil
                     ? "App 的基本資料目前只存這支手機。記帳、購物車、推薦偏好和使用習慣不會上傳到會員服務。"
                     : "只有你選填的基本資料會在 App 與網站同步。記帳、購物車、推薦偏好和使用習慣不會上傳到會員服務。")
                    .font(SMKFont.caption()).foregroundStyle(SMKColor.inkMuted)
                if profile.provider == "google", !profile.sub.isEmpty {
                    supportRow("基本資料", systemImage: "person.text.rectangle", route: .memberProfile)
                    #if DEBUG
                    Divider()
                    MemberDeviceClaimsView().id(auth.identityGeneration)
                    if let gate = memberScreenAccess?.stagingGate {
                        Divider()
                        MemberStagingGateView(gate: gate)
                    }
                    #endif
                }
                Button("登出") { auth.signOut() }
                    .frame(minHeight: 44)
                    .foregroundStyle(SMKColor.coral)
            } else {
                Button {
                    Task { await auth.signInWithGoogle() }
                } label: {
                    Label(auth.busy ? "登入中…" : "使用 Google 登入", systemImage: "person.crop.circle")
                }
                .buttonStyle(HardButtonStyle(fill: SMKColor.card, isEnabled: !auth.busy))
                .disabled(auth.busy)
                SignInWithAppleButton(.signIn) { request in
                    request.requestedScopes = [.fullName, .email]
                } onCompletion: { result in
                    auth.handleApple(result: result)
                }
                .signInWithAppleButtonStyle(.whiteOutline)
                .frame(maxWidth: .infinity, minHeight: 48)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                Text("不登入也能使用記帳和購物車。Google 登入可使用會員基本資料與帳號管理。")
                    .font(SMKFont.caption()).foregroundStyle(SMKColor.inkMuted)
                if let error = auth.lastError {
                    Text(error).font(SMKFont.caption()).foregroundStyle(SMKColor.coral)
                }
            }
            Divider()
            supportRow("申請刪除帳號", systemImage: "person.crop.circle.badge.minus", route: .accountDeletion)
        }
        .padding(14).hardCard()
    }

    // MARK: 通知
    private var notificationsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Toggle("降價自動通知", isOn: Binding(
                get: { prefs.priceDropNotifications != false },
                set: { prefs.priceDropNotifications = $0; prefs.save() }
            ))
            .font(SMKFont.body(15, weight: .bold))
            .tint(SMKColor.coral)
            Text("購物車和逛過的商品，降價就發本機通知；不用設定目標價。商品頁也可以單獨開「價格變動提醒」。")
                .font(SMKFont.caption()).foregroundStyle(SMKColor.inkMuted)
            Divider()
            Toggle("每天提醒我記帳", isOn: Binding(
                get: { prefs.ledgerReminder == true },
                set: { on in
                    prefs.ledgerReminder = on
                    prefs.save()
                    LedgerReminder.setEnabled(on, hour: LedgerReminder.usualHourFromDisk())
                }
            ))
            .font(SMKFont.body(15, weight: .bold))
            .tint(SMKColor.coral)
            Text("時間照你平常用 App 的活躍時段自動推估。")
                .font(SMKFont.caption()).foregroundStyle(SMKColor.inkMuted)
        }
        .padding(16).hardCard()
    }

    // MARK: 外觀與動畫
    private var appearanceCard: some View {
        let selected = AppearanceMode.resolve(appearanceRaw)
        return VStack(alignment: .leading, spacing: 10) {
            Label("App 外觀", systemImage: "paintbrush").font(SMKFont.heading(16))
            ForEach(AppearanceMode.allCases) { mode in
                Button {
                    appearanceRaw = mode.rawValue
                } label: {
                    HStack {
                        Label(mode.title, systemImage: mode.icon)
                        Spacer()
                        if selected == mode { Image(systemName: "checkmark").accessibilityHidden(true) }
                    }
                    .font(SMKFont.body(15, weight: .semibold))
                    .foregroundStyle(selected == mode ? SMKColor.onYellow : SMKColor.ink)
                    .padding(.horizontal, 12).frame(minHeight: 44)
                    .background(selected == mode ? SMKColor.yellow : SMKColor.muted, in: Capsule())
                    .overlay(Capsule().strokeBorder(SMKColor.ink, lineWidth: 1.5))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected == mode ? .isSelected : [])
            }
            Text("只改這支手機上的 App；主畫面小工具仍跟隨系統。")
                .font(SMKFont.caption()).foregroundStyle(SMKColor.inkMuted)
            Divider()
            Toggle("減少動畫效果", isOn: Binding(
                get: { prefs.reduceAnimations == true },
                set: { prefs.reduceAnimations = $0; prefs.save() }
            ))
            .font(SMKFont.body(15, weight: .bold))
            .tint(SMKColor.coral)
            Text("開啟後彈出層和過場直接切換，不播彈性動畫。")
                .font(SMKFont.caption()).foregroundStyle(SMKColor.inkMuted)
        }
        .padding(16).hardCard()
    }

    private var appLockCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Toggle(isOn: Binding(get: { appLock.faceEnabled }, set: { value in
                Task { await appLock.changeFaceSetting(to: value) }
            })) {
                Label("Face ID 鎖定 App", systemImage: "faceid")
                    .font(SMKFont.body(15, weight: .bold))
            }
            .tint(SMKColor.coral)
            .disabled(appLock.gate.attempt != nil)
            Text("開啟任一鎖定方式後，每次從背景回來都會上鎖。小工具不會一起上鎖。")
                .font(SMKFont.caption()).foregroundStyle(SMKColor.inkMuted)
            Divider()
            Label("自訂 App 密碼", systemImage: "number").font(SMKFont.body(15, weight: .bold))
            Text("獨立的 6 位數，可在 Face ID 讀不到時使用，也可單獨開啟。")
                .font(SMKFont.caption()).foregroundStyle(SMKColor.inkMuted)
            Button(appLock.passcodeEnabled ? "更改 App 密碼" : "設定 App 密碼") { showAppPasscodeSetup = true }
                .buttonStyle(HardButtonStyle(fill: SMKColor.peach, isEnabled: appLock.gate.attempt == nil))
                .disabled(appLock.gate.attempt != nil)
            if appLock.passcodeEnabled {
                Button("關閉 App 密碼") { Task { await appLock.disablePasscode() } }
                    .font(SMKFont.body(14, weight: .semibold)).foregroundStyle(SMKColor.coral)
                    .frame(minHeight: 44)
                    .disabled(appLock.gate.attempt != nil)
            }
            if let message = appLock.message {
                Text(message).font(SMKFont.caption()).foregroundStyle(SMKColor.coral)
            }
        }
        .padding(16).hardCard()
        .sheet(isPresented: $showAppPasscodeSetup) { AppPasscodeEntry(purpose: .setup).environmentObject(appLock) }
    }

    // MARK: 記帳
    private var expenseCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Picker("常用記帳分類", selection: $prefs.quickExpenseCategory) {
                Text("未設定").tag(nil as ExpenseCategory?)
                ForEach(ExpenseCategory.allCases) { Text($0.rawValue).tag(Optional($0)) }
            }
            Text("設定後，這個分類會排在手勢記帳的第一格。")
                .font(SMKFont.caption()).foregroundStyle(SMKColor.inkMuted)
        }
        .padding(16).hardCard()
        .onChange(of: prefs.quickExpenseCategory) { _, _ in prefs.save() }
    }

    // MARK: 首頁與偏好
    private var goalCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("你最想做什麼")
                .font(SMKFont.heading(17))
                .foregroundStyle(SMKColor.ink)
            ForEach(UserGoal.allCases) { goal in
                Button {
                    prefs.goal = goal
                    prefs.save()
                } label: {
                    HStack {
                        Text(goal.title)
                            .font(SMKFont.body(15, weight: .bold))
                            .foregroundStyle(SMKColor.ink)
                        Spacer()
                        Circle()
                            .fill(prefs.goal == goal ? SMKColor.yellow : Color.clear)
                            .overlay(Circle().stroke(SMKColor.ink, lineWidth: 2))
                            .frame(width: 20, height: 20)
                    }
                }
                .buttonStyle(.plain)
            }
            Text("這會決定首頁哪個區塊排前面。")
                .font(SMKFont.caption(11))
                .foregroundStyle(SMKColor.inkMuted)
        }
        .padding(16)
        .hardCard()
    }

    private var categoryCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("想省的分類")
                .font(SMKFont.heading(17))
                .foregroundStyle(SMKColor.ink)
            FlowLayout(spacing: 8) {
                ForEach(UserPreferences.allCategories, id: \.self) { cat in
                    let selected = prefs.categories.contains(cat)
                    Button {
                        if selected { prefs.categories.removeAll { $0 == cat } }
                        else { prefs.categories.append(cat) }
                        prefs.save()
                    } label: {
                        Text(cat)
                            .font(SMKFont.body(13, weight: .bold))
                            .foregroundStyle(SMKColor.ink)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(selected ? SMKColor.yellow : SMKColor.card)
                            .clipShape(Capsule())
                            .overlay(Capsule().stroke(SMKColor.ink, lineWidth: 2))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(16)
        .hardCard()
    }

    private var budgetCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("每月網購預算")
                .font(SMKFont.heading(17))
                .foregroundStyle(SMKColor.ink)
            Text(prefs.monthlyBudget.map { "NT$ \($0)" } ?? "未設定")
                .font(SMKFont.heading(22))
                .foregroundStyle(SMKColor.coral)
            Slider(
                value: Binding(
                    get: { Double(prefs.monthlyBudget ?? 3000) },
                    set: { prefs.monthlyBudget = Int($0); prefs.save() }
                ),
                in: 500...20000, step: 500
            )
            .tint(SMKColor.yellow)
        }
        .padding(16)
        .hardCard()
    }

    private var browseCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("逛好康").font(SMKFont.heading(17))
            Picker("逛好康首選", selection: $prefs.featuredTopic) {
                Text("未設定").tag(nil as DealTopic?)
                ForEach(DealTopic.allCases) { Text($0.rawValue).tag(Optional($0)) }
            }
            Picker("商品排序", selection: $prefs.catalogPreference) {
                Text("預設").tag(nil as CatalogPreference?)
                ForEach(CatalogPreference.allCases) { Text($0.rawValue).tag(Optional($0)) }
            }
        }
        .padding(16).hardCard()
        .onChange(of: prefs.featuredTopic) { _, _ in prefs.save() }
        .onChange(of: prefs.catalogPreference) { _, _ in prefs.save() }
    }

    private var resetButton: some View {
        Button {
            onboardingDone = false
        } label: {
            Text("重新回答偏好問答")
        }
        .buttonStyle(HardButtonStyle(fill: SMKColor.peach))
    }

    // MARK: 聯絡支持
    // 用 value 型 NavigationLink(跟上一層設定選單同一種寫法,該處已驗證可推頁);
    // 舊的 destination 型加 .buttonStyle(.plain) 在 ScrollView 裡實機不觸發導覽。
    private var supportCard: some View {
        VStack(alignment: .leading, spacing: 4) {
            supportRow("問題回報", systemImage: "exclamationmark.bubble", route: .feedback)
            Divider()
            supportRow("常見問題", systemImage: "questionmark.bubble", route: .faq)
            Divider()
            supportRow("隱私權政策", systemImage: "hand.raised", route: .privacy)
            Divider()
            supportRow("服務條款", systemImage: "doc.text", route: .terms)
        }
        .padding(14).hardCard()
    }

    private func supportRow(_ title: String, systemImage: String, route: RootView.Tool) -> some View {
        NavigationLink(value: route) {
            HStack {
                Label(title, systemImage: systemImage)
                    .font(SMKFont.body(15, weight: .bold))
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 12))
                    .foregroundStyle(SMKColor.inkMuted)
                    .accessibilityHidden(true)
            }
            .foregroundStyle(SMKColor.ink)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: 關於
    private var appVersion: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?"
        return "v\(version)（\(build)）"
    }

    private var aboutCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("省錢屁孩日記").font(SMKFont.body(15, weight: .bold))
                Spacer()
                Text(appVersion).font(SMKFont.caption()).foregroundStyle(SMKColor.inkMuted)
            }
            Text("記帳、購物車與設定只存在這支手機；商品與價格每小時由本站同步。")
                .font(SMKFont.caption()).foregroundStyle(SMKColor.inkMuted)
            Text("購買按鈕會開啟酷澎分潤連結。")
                .font(SMKFont.caption()).foregroundStyle(SMKColor.inkMuted)
        }
        .padding(14).hardCard()
    }
}

// MARK: - 常見問題（離線內容,跟 App 實際行為一致）
struct FAQView: View {
    private let items: [(question: String, answer: String)] = [
        ("記帳資料存在哪裡？",
         "全部只存在這支手機裡，不會上傳到任何伺服器。刪除 App 會一併移除所有本機資料。"),
        ("降價通知怎麼運作？",
         "購物車裡和逛過的商品會自動追蹤，降價就發本機通知，不用設定目標價。商品頁也可以單獨開「價格變動提醒」，開了之後那個商品有漲跌都會通知。不想要通知的話，設定的「通知」區可以整個關掉。"),
        ("為什麼「購買」會跳到酷澎？",
         "App 裡的商品和價格來自酷澎，每小時同步一次，實際售價與庫存以酷澎頁面為準。購買連結是分潤連結，不會影響你的購買價格。"),
        ("動畫回顧在哪裡？",
         "在「記帳」分頁的週／月／年統計卡，有紀錄的期間下方會出現「動畫回顧」。播放中可以把單段分享成圖片，或把整段回顧輸出成影片。"),
        ("雲端同步什麼時候開放？",
         "即將開放。開始同步前會再跟你確認，不會自動上傳任何資料。"),
        ("手機載具小工具安全嗎？",
         "載具條碼只存在手機裡，由你手動開啟才會顯示在桌面小工具。看得到你手機主畫面的人也看得到條碼，不用時可以先移除小工具。"),
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(item.question).font(SMKFont.body(15, weight: .bold))
                        Text(item.answer).font(SMKFont.body(14)).foregroundStyle(SMKColor.inkMuted)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14).hardCard()
                }
            }
            .foregroundStyle(SMKColor.ink)
            .padding(16).padding(.bottom, 32)
        }
        .background(SMKColor.paper.ignoresSafeArea())
        .navigationTitle("常見問題").navigationBarTitleDisplayMode(.inline)
        .catalogShortcuts()
    }
}
