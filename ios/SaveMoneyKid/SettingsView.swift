import SwiftUI

// MARK: - 設定:問答答案隨時可改
struct SettingsView: View {
    @Binding var prefs: UserPreferences
    @AppStorage("smk.onboardingDone") private var onboardingDone = true

    var body: some View {
        ZStack {
            SMKColor.paper.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text("設定")
                        .font(SMKFont.title(26))
                        .foregroundStyle(SMKColor.ink)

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
