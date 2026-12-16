import SwiftUI
import AuthenticationServices

// MARK: - 設定:問答答案隨時可改
struct SettingsView: View {
    @Binding var prefs: UserPreferences
    @AppStorage("smk.onboardingDone") private var onboardingDone = true
    @EnvironmentObject private var auth: AuthManager

    var body: some View {
        ZStack {
            SMKColor.paper.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text("設定")
                        .font(SMKFont.title(26))
                        .foregroundStyle(SMKColor.ink)

                    accountCard
                    goalCard
                    categoryCard
                    budgetCard
                    extraPreferences
                    affiliateCard
                    resetButton
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 32)
            }
        }
    }

    private var accountCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("帳號").font(SMKFont.heading(17))
            if let profile = auth.profile {
                Label(profile.name.isEmpty ? profile.email : "\(profile.name)（\(profile.email)）",
                      systemImage: "person.crop.circle.fill")
                    .font(SMKFont.body(15, weight: .bold))
                Text("記帳、購物車、設定和推薦的雲端同步即將開放；同步開始前會再跟你確認。")
                    .font(SMKFont.caption()).foregroundStyle(SMKColor.inkMuted)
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
                Text("登入後，記帳、購物車和設定可以跟著帳號同步（即將開放）。")
                    .font(SMKFont.caption()).foregroundStyle(SMKColor.inkMuted)
                if let error = auth.lastError {
                    Text(error).font(SMKFont.caption()).foregroundStyle(SMKColor.coral)
                }
            }
        }
        .padding(14).hardCard()
    }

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

    private var extraPreferences: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("快速入口與排序").font(SMKFont.heading(17))
            Text("通知").font(SMKFont.heading(17)).padding(.top, 6)
            Toggle("降價自動通知", isOn: Binding(
                get: { prefs.priceDropNotifications != false },
                set: { prefs.priceDropNotifications = $0; prefs.save() }
            ))
            .font(SMKFont.body(15, weight: .bold))
            .tint(SMKColor.coral)
            Text("購物車和逛過的商品，降價就發本機通知；不用設定目標價。")
                .font(SMKFont.caption()).foregroundStyle(SMKColor.inkMuted)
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
            Text("動畫").font(SMKFont.heading(17)).padding(.top, 6)
            Toggle("減少動畫效果", isOn: Binding(
                get: { prefs.reduceAnimations == true },
                set: { prefs.reduceAnimations = $0; prefs.save() }
            ))
            .font(SMKFont.body(15, weight: .bold))
            .tint(SMKColor.coral)
            Text("開啟後彈出層和過場直接切換，不播彈性動畫。")
                .font(SMKFont.caption()).foregroundStyle(SMKColor.inkMuted)
            NavigationLink {
                FeedbackView()
            } label: {
                Label("問題回報", systemImage: "exclamationmark.bubble")
                    .font(SMKFont.body(15, weight: .bold))
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            }
            .buttonStyle(.plain)
            .padding(.top, 6)
            Picker("逛好康首選", selection: $prefs.featuredTopic) {
                Text("未設定").tag(nil as DealTopic?)
                ForEach(DealTopic.allCases) { Text($0.rawValue).tag(Optional($0)) }
            }
            Picker("商品排序", selection: $prefs.catalogPreference) {
                Text("預設").tag(nil as CatalogPreference?)
                ForEach(CatalogPreference.allCases) { Text($0.rawValue).tag(Optional($0)) }
            }
            Picker("常用記帳分類", selection: $prefs.quickExpenseCategory) {
                Text("未設定").tag(nil as ExpenseCategory?)
                ForEach(ExpenseCategory.allCases) { Text($0.rawValue).tag(Optional($0)) }
            }
        }
        .padding(16).hardCard()
        .onChange(of: prefs.featuredTopic) { _, _ in prefs.save() }
        .onChange(of: prefs.catalogPreference) { _, _ in prefs.save() }
        .onChange(of: prefs.quickExpenseCategory) { _, _ in prefs.save() }
    }

    private var affiliateCard: some View {
        HStack(spacing: 8) {
            Image(systemName: "link")
                .foregroundStyle(SMKColor.inkMuted)
            Text("購買按鈕會開啟酷澎分潤連結；商品與價格每小時由本站同步。")
                .font(SMKFont.caption())
                .foregroundStyle(SMKColor.inkMuted)
        }
        .padding(12)
        .hardCard(fill: SMKColor.muted, radius: 12)
    }

    private var resetButton: some View {
        Button {
            onboardingDone = false
        } label: {
            Text("重新回答偏好問答")
        }
        .buttonStyle(HardButtonStyle(fill: SMKColor.peach))
    }
}
