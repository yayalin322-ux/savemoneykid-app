import SwiftUI

// MARK: - 第一次開啟的偏好問答
// 第一題問「為什麼下載這個 App」(想省錢 / 想挖好康),
// 答案決定首頁區塊順序。每一題都可以跳過,之後在設定改。

struct OnboardingView: View {
    var onFinish: () -> Void

    @State private var step = 0
    @State private var prefs = UserPreferences.load()
    private let totalSteps = 6

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    Text("第 \(step + 1) / \(totalSteps) 題").font(SMKFont.body(14, weight: .bold))
                    Spacer()
                    Button("略過剩餘題目") { finish(skipped: true) }.frame(minHeight: 44)
                }
                ProgressView(value: Double(step + 1), total: Double(totalSteps)).tint(SMKColor.coral)
                    .accessibilityLabel("問答進度")
                Group {
                    switch step {
                    case 0: goalStep
                    case 1: categoryStep
                    case 2: choiceStep("平常想逛哪種好康？", "你選的入口會排在逛好康上方。", choices: DealTopic.allCases,
                                       selected: prefs.featuredTopic, label: { $0.rawValue }) { prefs.featuredTopic = $0 }
                    case 3: choiceStep("想怎麼看商品？", "可以從低價商品開始，也可以依你的偏好看推薦。", choices: CatalogPreference.allCases,
                                       selected: prefs.catalogPreference, label: { $0.rawValue }) { prefs.catalogPreference = $0 }
                    case 4: choiceStep("記帳最常用哪個分類？", "只把常用分類排到最前，不會幫你選好或自動記帳。", choices: ExpenseCategory.allCases,
                                       selected: prefs.quickExpenseCategory, label: { $0.rawValue }) { prefs.quickExpenseCategory = $0 }
                    default: budgetStep
                    }
                }
                Button(step == totalSteps - 1 ? "開始逛" : "下一題") { next() }.buttonStyle(HardButtonStyle())
                HStack {
                    Button("上一題") { step -= 1 }.disabled(step == 0)
                    Spacer()
                    Button("略過這題") { skipQuestion() }
                }.frame(minHeight: 44)
            }
            .foregroundStyle(SMKColor.ink).padding(19).padding(.bottom, 26)
        }
        .background(SMKColor.paper.ignoresSafeArea())
    }

    private func choiceStep<Choice: Identifiable & Equatable>(_ question: String, _ note: String, choices: [Choice],
                     selected: Choice?, label: @escaping (Choice) -> String,
                     choose: @escaping (Choice) -> Void) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(question).font(SMKFont.title(24))
            Text(note).font(SMKFont.body(14)).foregroundStyle(SMKColor.inkMuted)
            ForEach(choices) { option in
                Button { choose(option) } label: {
                    HStack {
                        Text(label(option)).font(SMKFont.body(16, weight: .bold))
                        Spacer()
                        Image(systemName: selected == option ? "checkmark.circle.fill" : "circle")
                    }.frame(minHeight: 44).padding(.horizontal, 12)
                        .hardCard(fill: selected == option ? SMKColor.peach : SMKColor.card)
                }.buttonStyle(.plain).accessibilityAddTraits(selected == option ? .isSelected : [])
            }
        }
    }

    // 第一題：使用動機
    private var goalStep: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("你下載這個 App,\n最想做什麼?")
                .font(SMKFont.title(26))
                .foregroundStyle(SMKColor.ink)

            Text("首頁會照你的答案排序,之後隨時可以改。")
                .font(SMKFont.body(14))
                .foregroundStyle(SMKColor.inkMuted)

            ForEach(UserGoal.allCases) { goal in
                Button {
                    prefs.goal = goal
                } label: {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(goal.title)
                                .font(SMKFont.heading(18))
                                .foregroundStyle(SMKColor.ink)
                            Text(goal.subtitle)
                                .font(SMKFont.body(13))
                                .foregroundStyle(SMKColor.inkMuted)
                        }
                        Spacer()
                        Circle()
                            .fill(prefs.goal == goal ? SMKColor.yellow : Color.clear)
                            .overlay(Circle().stroke(SMKColor.ink, lineWidth: 2))
                            .frame(width: 24, height: 24)
                    }
                    .padding(16)
                    .hardCard(fill: prefs.goal == goal ? SMKColor.peach : SMKColor.card)
                }
                .buttonStyle(.plain)
            }
        }
    }

    // 第二題:想省哪一類(可複選)
    private var categoryStep: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("平常最想省哪一類?")
                .font(SMKFont.title(26))
                .foregroundStyle(SMKColor.ink)

            Text("選過的分類會排在前面,不選也沒關係。")
                .font(SMKFont.body(14))
                .foregroundStyle(SMKColor.inkMuted)

            FlowLayout(spacing: 10) {
                ForEach(UserPreferences.allCategories, id: \.self) { cat in
                    let selected = prefs.categories.contains(cat)
                    Button {
                        if selected {
                            prefs.categories.removeAll { $0 == cat }
                        } else {
                            prefs.categories.append(cat)
                        }
                    } label: {
                        Text(cat)
                            .font(SMKFont.body(14, weight: .bold))
                            .foregroundStyle(SMKColor.ink)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .background(selected ? SMKColor.yellow : SMKColor.card)
                            .clipShape(Capsule())
                            .overlay(Capsule().stroke(SMKColor.ink, lineWidth: 2))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var budgetStep: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("每月網購預算大約多少？").font(SMKFont.title(24))
            Text("可選填，本版只在本機記下，不會用來發通知。")
                .font(SMKFont.body(14)).foregroundStyle(SMKColor.inkMuted)
            Text(prefs.monthlyBudget.map { "NT$\($0.formatted())" } ?? "未設定")
                .font(SMKFont.title(30)).foregroundStyle(SMKColor.coral)
            Slider(value: Binding(get: { Double(prefs.monthlyBudget ?? 3000) }, set: { prefs.monthlyBudget = Int($0) }),
                   in: 500...20000, step: 500).tint(SMKColor.coral)
                .accessibilityLabel("每月網購預算")
            if prefs.monthlyBudget != nil { Button("清除預算") { prefs.monthlyBudget = nil }.frame(minHeight: 44) }
        }
    }

    private func next() {
        if step + 1 == totalSteps { finish(skipped: false) } else { step += 1 }
    }

    private func skipQuestion() {
        switch step {
        case 0: prefs.goal = nil
        case 1: prefs.categories = []
        case 2: prefs.featuredTopic = nil
        case 3: prefs.catalogPreference = nil
        case 4: prefs.quickExpenseCategory = nil
        default: prefs.monthlyBudget = nil
        }
        if step + 1 == totalSteps { finish(skipped: true) } else { step += 1 }
    }

    private func finish(skipped: Bool) {
        prefs.didSkipOnboarding = skipped
        prefs.save()
        onFinish()
    }
}

// 簡易換行排列(給分類膠囊用)
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 0
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0
        for sub in subviews {
            let size = sub.sizeThatFits(.unspecified)
            if x + size.width > width {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: width, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowHeight: CGFloat = 0
        for sub in subviews {
            let size = sub.sizeThatFits(.unspecified)
            if x + size.width > bounds.maxX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            sub.place(at: CGPoint(x: x, y: y), proposal: .unspecified)
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}
