import SwiftUI
import Charts
import UIKit
import AudioToolbox
import UserNotifications

extension View {
    /// 點空白處收起鍵盤（不干擾按鈕點擊）。
    func endEditingOnTap() -> some View {
        simultaneousGesture(TapGesture().onEnded {
            UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        })
    }
}

struct ExpenseDraft: Identifiable {
    let id = UUID()
    var entry: Expense?
    var isRepeat = false
}

struct ExpenseEditor: View {
    @EnvironmentObject private var store: LocalStore
    @Environment(\.dismiss) private var dismiss
    @FocusState private var amountFocused: Bool
    @State private var amount: String
    @State private var category: ExpenseCategory?
    @State private var note: String
    @State private var date: Date
    let draft: ExpenseDraft

    init(draft: ExpenseDraft) {
        self.draft = draft
        _amount = State(initialValue: draft.entry.map { String($0.amount) } ?? "")
        _category = State(initialValue: draft.entry?.category)
        _note = State(initialValue: draft.isRepeat ? "" : (draft.entry?.note ?? ""))
        _date = State(initialValue: draft.isRepeat ? Date() : (draft.entry?.date ?? Date()))
    }

    private var isEdit: Bool { draft.entry != nil && !draft.isRepeat }
    private var title: String { isEdit ? "編輯這筆" : (draft.isRepeat ? "快速重記" : "記一筆") }
    private var orderedCategories: [ExpenseCategory] {
        guard let frequent = UserPreferences.load().quickExpenseCategory else { return ExpenseCategory.allCases }
        return [frequent] + ExpenseCategory.allCases.filter { $0 != frequent }
    }
    private var canSave: Bool { Expense.validAmount(amount) != nil && category != nil && note.count <= 120 }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 10) {
                            Text("NT$").font(SMKFont.heading(15))
                            TextField("金額", text: $amount)
                                .font(SMKFont.title(30))
                                .keyboardType(.numberPad)
                                .focused($amountFocused)
                                .accessibilityLabel("金額，台幣整數")
                        }
                        .padding(12).hardCard()
                        if !amount.isEmpty && Expense.validAmount(amount) == nil {
                            Text("請輸入 1 到 999,999,999 元的整數。")
                                .font(SMKFont.caption()).foregroundStyle(SMKColor.coral)
                        }
                        Text("分類").font(SMKFont.heading(16))
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 90), spacing: 8)], spacing: 8) {
                            ForEach(orderedCategories) { choice in
                                Button {
                                    category = choice
                                    amountFocused = false
                                } label: {
                                    Label(choice.rawValue, systemImage: choice.icon)
                                        .font(SMKFont.body(14, weight: .semibold))
                                        .frame(maxWidth: .infinity, minHeight: 44)
                                        .background(category == choice ? SMKColor.yellow : SMKColor.muted, in: Capsule())
                                        .overlay(Capsule().strokeBorder(SMKColor.ink, lineWidth: 1.5))
                                }
                                .buttonStyle(.plain)
                                .accessibilityAddTraits(category == choice ? .isSelected : [])
                            }
                        }
                        DatePicker("時間", selection: $date, in: ...Date(),
                                   displayedComponents: [.date, .hourAndMinute])
                        TextField("備註（可略過）", text: $note)
                            .textFieldStyle(.roundedBorder)
                            .submitLabel(.done)
                        if note.count > 120 {
                            Text("備註最多 120 字。").font(SMKFont.caption()).foregroundStyle(SMKColor.coral)
                        }
                    }
                    .padding(15).hardCard()
                    if let problem = store.storageProblem {
                        Text(problem).font(SMKFont.caption()).foregroundStyle(SMKColor.coral)
                    }
                    Button(isEdit ? "儲存修改" : "存入", action: save)
                        .buttonStyle(HardButtonStyle(isEnabled: canSave))
                        .disabled(!canSave)
                }
                .foregroundStyle(SMKColor.ink)
                .padding(16)
            }
            .background(SMKColor.paper.ignoresSafeArea())
            .scrollDismissesKeyboard(.interactively)
            .endEditingOnTap()
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .catalogShortcuts()
            .catalogDestinations()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("完成") { amountFocused = false }
                }
            }
        }
        .onAppear { amountFocused = draft.entry == nil }
    }

    private func save() {
        guard let value = Expense.validAmount(amount), let category else { return }
        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        var entry = (draft.isRepeat ? nil : draft.entry) ?? Expense(amount: value, category: category, note: trimmedNote)
        entry.amount = value
        entry.category = category
        entry.note = trimmedNote
        entry.date = date
        if store.save(entry) { dismiss() }
    }
}

struct ExpenseShortcut: View {
    @EnvironmentObject private var store: LocalStore
    @State private var draft: ExpenseDraft?
    let showLedger: (() -> Void)?

    private var latest: Expense? { store.data.expenses.last }

    var body: some View {
        Group {
            if let showLedger {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("本月支出").font(SMKFont.heading(16))
                        Spacer()
                        Text("本機帳本").font(SMKFont.caption()).foregroundStyle(SMKColor.inkMuted)
                    }
                    Text("NT$\(total.formatted())").font(SMKFont.title(30)).foregroundStyle(SMKColor.coral)
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 12) { newExpenseButton; monthButton(showLedger) }
                        VStack(spacing: 12) { newExpenseButton; monthButton(showLedger) }
                    }
                    if let latest {
                        Divider()
                        repeatButton(latest)
                    }
                }
                .padding(14).hardCard()
            } else {
                VStack(alignment: .leading, spacing: 12) {
                    newExpenseButton
                    if let latest {
                        repeatButton(latest).padding(12).hardCard()
                    }
                }
            }
        }
        .foregroundStyle(SMKColor.ink)
        .sheet(item: $draft) { ExpenseEditor(draft: $0).environmentObject(store) }
    }

    private var newExpenseButton: some View {
        Button { draft = ExpenseDraft() } label: { Label("記一筆", systemImage: "plus").fixedSize() }
            .buttonStyle(HardButtonStyle())
    }

    private func monthButton(_ showLedger: @escaping () -> Void) -> some View {
        Button(action: showLedger) { Text("看統計分析").fixedSize() }
            .buttonStyle(HardButtonStyle(fill: SMKColor.card))
    }

    private func repeatButton(_ latest: Expense) -> some View {
        Button { draft = ExpenseDraft(entry: latest, isRepeat: true) } label: {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("快速重記").font(SMKFont.heading(16))
                    Text("帶入上一筆，可改再存").font(SMKFont.caption()).foregroundStyle(SMKColor.inkMuted)
                }
                Spacer(minLength: 3)
                Text("\(latest.category.rawValue) NT$\(latest.amount.formatted())")
                    .font(SMKFont.body(14, weight: .bold)).foregroundStyle(SMKColor.coral)
                    .multilineTextAlignment(.trailing)
                Image(systemName: "chevron.right").font(.system(size: 12)).accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }.buttonStyle(.plain)
    }

    private var total: Int {
        store.data.expenses(inMonthOf: .now).reduce(0) { $0 + $1.amount }
    }
}

struct LedgerView: View {
    @EnvironmentObject private var store: LocalStore
    @State private var period: ExpensePeriod = .month
    @State private var offset = 0
    @State private var edit: ExpenseDraft?
    @State private var deleting: Expense?
    @State private var showWeeklyReview = false
    @State private var reminderOn = UserPreferences.load().ledgerReminder ?? false
    @EnvironmentObject private var catalog: CatalogStore

    /// 看帳推好康:依本月記帳分類從本站商品挑。
    private var recommendations: [Product] {
        ExpenseRecommendations.recommend(products: catalog.products, expenses: store.data.expenses)
    }

    enum ExpensePeriod: String, CaseIterable, Identifiable {
        case week = "週", month = "月", year = "年"
        var id: String { rawValue }
        var component: Calendar.Component {
            switch self { case .week: return .weekOfYear; case .month: return .month; case .year: return .year }
        }
        var previousLabel: String {
            switch self { case .week: return "上一週"; case .month: return "上個月"; case .year: return "前一年" }
        }
        var nextLabel: String {
            switch self { case .week: return "下一週"; case .month: return "下個月"; case .year: return "後一年" }
        }
    }

    /// 目前選的統計區間（週一～日 / 整月 / 整年）。
    private var interval: DateInterval {
        let cal = Calendar.current
        let base = cal.date(byAdding: period.component, value: offset, to: .now) ?? .now
        return cal.dateInterval(of: period.component, for: base) ?? DateInterval(start: base, duration: 0)
    }
    private var entries: [Expense] {
        store.data.expenses.filter { interval.contains($0.date) }.sorted { $0.date > $1.date }
    }
    private var total: Int { entries.reduce(0) { $0 + $1.amount } }

    /// 圖表資料：週=每天（日～六）、月=有支出的日子、年=十二個月。
    private var chartData: [(label: String, amount: Int)] {
        let cal = Calendar.current
        switch period {
        case .week:
            return (0..<7).map { i in
                let day = cal.date(byAdding: .day, value: i, to: interval.start) ?? interval.start
                let sum = entries.filter { cal.isDate($0.date, inSameDayAs: day) }.reduce(0) { $0 + $1.amount }
                return (day.formatted(.dateTime.weekday(.narrow)), sum)
            }
        case .month:
            return entries.reduce(into: [Int: Int]()) { result, entry in
                result[cal.component(.day, from: entry.date), default: 0] += entry.amount
            }.sorted { $0.key < $1.key }.map { ("\($0.key) 日", $0.value) }
        case .year:
            let monthly = entries.reduce(into: [Int: Int]()) { result, entry in
                result[cal.component(.month, from: entry.date), default: 0] += entry.amount
            }
            return (1...12).map { ("\($0) 月", monthly[$0] ?? 0) }
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    ExpenseShortcut(showLedger: nil)
                    SwipeExpenseCard()
                    if let problem = store.storageProblem {
                        Text(problem).font(SMKFont.caption()).foregroundStyle(SMKColor.coral)
                    }
                    overview
                    reminderCard
                    if !recommendations.isEmpty {
                        Text("看帳推好康").font(SMKFont.heading())
                        Text("依你這個月的記帳分類，從本站商品挑的；點進去看價格走勢。")
                            .font(SMKFont.caption(13)).foregroundStyle(SMKColor.inkMuted)
                        ForEach(recommendations) { item in
                            NavigationLink(value: item) { ProductCard(product: item) }.buttonStyle(.plain)
                        }
                    }
                    Text("支出明細").font(SMKFont.heading())
                    if entries.isEmpty {
                        Text("這段期間還沒有支出紀錄。").foregroundStyle(SMKColor.inkMuted)
                    }
                    ForEach(groupedEntries) { group in
                        Text(group.label).font(SMKFont.heading(15)).foregroundStyle(SMKColor.inkMuted)
                            .padding(.top, 6)
                        ForEach(group.items) { entry in
                            SwipeToRemove(remove: { store.removeExpense(entry.id) }) {
                            HStack(spacing: 10) {
                                Image(systemName: entry.category.icon)
                                    .font(.system(size: 15))
                                    .frame(width: 36, height: 36)
                                    .background(SMKColor.yellow, in: Circle())
                                    .overlay(Circle().stroke(SMKColor.ink, lineWidth: 1.5))
                                Button { edit = ExpenseDraft(entry: entry) } label: {
                                    HStack {
                                        VStack(alignment: .leading, spacing: 3) {
                                            Text(entry.subcategory.map { "\(entry.category.rawValue) · \($0)" } ?? entry.category.rawValue)
                                                .font(SMKFont.body(15, weight: .bold))
                                            HStack(spacing: 6) {
                                                Text(entry.date, format: .dateTime.hour().minute())
                                                if !entry.note.isEmpty { Text("· \(entry.note)").lineLimit(1) }
                                            }
                                            .font(SMKFont.caption()).foregroundStyle(SMKColor.inkMuted)
                                        }
                                        Spacer(minLength: 8)
                                        Text("NT$\(entry.amount.formatted())").font(SMKFont.body(15, weight: .bold))
                                    }
                                    .frame(minHeight: 44).contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .accessibilityHint("編輯這筆支出")
                                Button(role: .destructive) { deleting = entry } label: {
                                    Image(systemName: "trash").frame(width: 44, height: 44)
                                }
                                .buttonStyle(.plain).foregroundStyle(SMKColor.coral)
                                .accessibilityLabel("刪除\(entry.category.rawValue)支出")
                            }
                            .padding(10).hardCard()
                            }
                        }
                    }
                }
                .foregroundStyle(SMKColor.ink)
                .padding(16).padding(.bottom, 24)
            }
            .background(SMKColor.paper.ignoresSafeArea())
            .endEditingOnTap()
            .navigationTitle("記帳").navigationBarTitleDisplayMode(.inline)
            .catalogShortcuts()
            .catalogDestinations()
        }
        .sheet(item: $edit) { ExpenseEditor(draft: $0).environmentObject(store) }
        .fullScreenCover(isPresented: $showWeeklyReview) {
            PeriodReviewView(summary: PeriodSummary(period: period, entries: entries,
                                                    all: store.data.expenses, interval: interval))
        }
        .confirmationDialog("要刪除這筆支出嗎？", isPresented: Binding(
            get: { deleting != nil }, set: { if !$0 { deleting = nil } }
        ), titleVisibility: .visible, presenting: deleting) { entry in
            Button("刪除", role: .destructive) { store.removeExpense(entry.id); deleting = nil }
        }
    }

    private struct DayGroup: Identifiable {
        let day: Date
        let label: String
        let items: [Expense]
        var id: Date { day }
    }

    /// 明細按日期分組（今天／昨天／幾月幾號星期幾），組內新的在前。
    private var groupedEntries: [DayGroup] {
        let cal = Calendar.current
        return Dictionary(grouping: entries) { cal.startOfDay(for: $0.date) }
            .sorted { $0.key > $1.key }
            .map { day, items in
                let label: String
                if cal.isDateInToday(day) { label = "今天" }
                else if cal.isDateInYesterday(day) { label = "昨天" }
                else { label = day.formatted(.dateTime.month().day().weekday(.abbreviated)) }
                return DayGroup(day: day, label: label, items: items.sorted { $0.date > $1.date })
            }
    }

    /// 每天記帳提醒:時間依最常記帳的整點,沒有紀錄預設晚上 9 點。
    private var reminderCard: some View {
        let hour = LedgerReminder.usualHour(store.data.expenses)
        return VStack(alignment: .leading, spacing: 8) {
            Toggle("每天提醒我記帳", isOn: $reminderOn)
                .font(SMKFont.body(15, weight: .bold))
                .tint(SMKColor.coral)
                .onChange(of: reminderOn) { _, on in
                    var prefs = UserPreferences.load()
                    prefs.ledgerReminder = on
                    prefs.save()
                    LedgerReminder.setEnabled(on, hour: hour)
                }
            Text(reminderOn
                 ? "每天 \(hour):00 發本機通知，時間取自你平常用 App 和記帳的活躍時段。"
                 : "打開後每天 \(hour):00 提醒你記帳；這個時間是看你平常什麼時候在用 App 推估的，會跟著你的使用習慣調。")
                .font(SMKFont.caption()).foregroundStyle(SMKColor.inkMuted)
        }
        .padding(14).hardCard()
    }

    private var overview: some View {
        VStack(alignment: .leading, spacing: 10) {
            Picker("統計區間", selection: $period) {
                ForEach(ExpensePeriod.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .onChange(of: period) { _, _ in offset = 0 }
            HStack {
                Button { withAnimation(.smkSpring) { offset -= 1 } } label: { Image(systemName: "chevron.left").frame(width: 44, height: 44) }
                    .accessibilityLabel(period.previousLabel)
                Spacer()
                switch period {
                case .week:
                    Text("\(interval.start, format: .dateTime.month().day()) – \(interval.end.addingTimeInterval(-86400), format: .dateTime.month().day())")
                        .font(SMKFont.heading(17))
                case .month:
                    Text(interval.start, format: .dateTime.year().month()).font(SMKFont.heading(17))
                case .year:
                    Text(interval.start, format: .dateTime.year()).font(SMKFont.heading(17))
                }
                Spacer()
                Button { withAnimation(.smkSpring) { offset += 1 } } label: { Image(systemName: "chevron.right").frame(width: 44, height: 44) }
                    .disabled(offset == 0).accessibilityLabel(period.nextLabel)
            }
            Text("NT$\(total.formatted())").font(SMKFont.title(30)).foregroundStyle(SMKColor.coral)
                .contentTransition(.numericText())
                .animation(.smkSpring, value: total)
            if !entries.isEmpty {
                Button { showWeeklyReview = true } label: {
                    Label(offset == 0
                          ? (period == .year ? "今年動畫回顧" : "本\(period.rawValue)動畫回顧")
                          : "這段動畫回顧",
                          systemImage: "play.rectangle.fill")
                }
                .buttonStyle(HardButtonStyle(fill: SMKColor.peach))
                .accessibilityHint("播放 Wrapped 風格的統計動畫,可分享成圖片")
            }
            let chart = chartData
            if !chart.isEmpty {
                Text(period == .week ? "每日支出" : period == .month ? "每日支出" : "每月支出").font(SMKFont.heading(15))
                Chart {
                    ForEach(chart, id: \.label) { item in
                        BarMark(x: .value("時間", item.label), y: .value("金額", item.amount))
                            .foregroundStyle(SMKColor.coral)
                    }
                }
                .frame(height: 140)
                .animation(.smkSpring, value: period)
                .animation(.smkSpring, value: offset)
                .accessibilityLabel("支出長條圖")
            }
            if entries.count > 1 {
                let average = total / max(entries.count, 1)
                Text("共 \(entries.count) 筆 · 平均每筆 NT$\(average.formatted())")
                    .font(SMKFont.caption(13)).foregroundStyle(SMKColor.inkMuted)
            }
            ForEach(ExpenseCategory.allCases) { category in
                let amount = entries.filter { $0.category == category }.reduce(0) { $0 + $1.amount }
                if amount > 0 {
                    ProgressView(value: Double(amount), total: Double(max(total, 1))) {
                        HStack {
                            Text(category.rawValue)
                            Spacer()
                            Text("NT$\(amount.formatted())")
                        }.font(SMKFont.caption(13))
                    }.tint(SMKColor.coral)
                }
            }
        }
        .padding(14).hardCard()
    }
}


// MARK: - 看帳推薦:依記帳分類關鍵字比對本站商品名,簡單規則不聯網
enum ExpenseRecommendations {
    /// 記帳分類 → 商品名關鍵字(比對 displayName)。
    static let keywords: [ExpenseCategory: [String]] = [
        .breakfast: ["吐司", "麥片", "咖啡", "豆漿", "飯糰", "鬆餅"],
        .lunch: ["便當", "泡麵", "調理", "微波", "咖哩", "湯"],
        .dinner: ["便當", "泡麵", "火鍋", "調理", "燒肉"],
        .drinks: ["咖啡", "茶", "飲料", "水壺", "保溫", "果汁", "汽水", "氣泡"],
        .snack: ["餅乾", "零食", "蛋糕", "巧克力", "洋芋片"],
        .food: ["水果", "泡麵", "火鍋", "調理", "米"],
        .transit: ["行動電源", "耳機", "機車"],
        .travel: ["旅行", "行李箱", "頸枕", "盥洗", "登機"],
        .telecom: ["行動電源", "充電", "傳輸線", "手機殼", "耳機"],
        .shopping: ["收納", "保溫杯", "包包"],
        .supplies: ["衛生紙", "清潔", "洗衣", "洗碗", "垃圾袋", "洗髮"],
        .home: ["收納", "清潔", "除濕", "掛勾", "延長線"],
        .entertainment: ["耳機", "遊戲", "滑鼠", "鍵盤", "手把"],
        .medical: ["保健", "維他命", "口罩", "痠痛", "OK繃"],
        .education: ["書", "文具", "筆記"],
        .social: ["禮盒", "禮物"],
        .investment: [],
        .other: []
    ]

    /// 本月花最多的前兩個分類各挑幾件在降價的商品;湊不滿就用全站降價排行補。
    static func recommend(products: [Product], expenses: [Expense], limit: Int = 3) -> [Product] {
        let cal = Calendar.current
        let monthExpenses = expenses.filter { cal.isDate($0.date, equalTo: .now, toGranularity: .month) }
        let ranked = monthExpenses.reduce(into: [ExpenseCategory: Int]()) { $0[$1.category, default: 0] += $1.amount }
            .sorted { $0.value > $1.value }.map(\.key)
        var picked: [Product] = []
        var seen = Set<String>()
        func take(_ candidates: [Product]) {
            for product in candidates where picked.count < limit && !seen.contains(product.id) {
                picked.append(product); seen.insert(product.id)
            }
        }
        for category in ranked.prefix(2) {
            let words = keywords[category] ?? []
            guard !words.isEmpty else { continue }
            take(products.filter { product in words.contains { product.name.contains($0) } }
                .sorted { $0.dropFromHighPercent > $1.dropFromHighPercent })
        }
        if picked.count < limit {
            take(products.sorted { $0.dropFromHighPercent > $1.dropFromHighPercent })
        }
        return picked
    }
}

// MARK: - 每天記帳提醒(本機通知,時間取最常記帳的整點)
enum LedgerReminder {
    static let notificationID = "smk.ledgerReminder"

    /// 通知時段:看她什麼時候在用 App、什麼時候記帳,取最活躍的整點;沒有紀錄預設 21:00。
    static func usualHour(_ expenses: [Expense]) -> Int {
        NotificationTiming.activeHour(expenses: expenses)
    }

    static func setEnabled(_ on: Bool, hour: Int) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [notificationID])
        guard on else { return }
        center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
            guard granted else { return }
            let content = UNMutableNotificationContent()
            content.title = "記一筆"
            content.body = "今天有花錢嗎？滑一下就記好。"
            content.sound = .default
            var components = DateComponents()
            components.hour = hour
            components.minute = 0
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
            center.add(UNNotificationRequest(identifier: notificationID, content: content, trigger: trigger))
        }
    }
}

// MARK: - 數字扇形轉盤:千/百/十/個四個位數,按住滑到 0-9 放開;超過 9999 直接用文字欄打
struct AmountDialRow: View {
    @Binding var amount: String
    @State private var activeDial: Int?    // 0=千 1=百 2=十 3=個
    @State private var activeDigit: Int?

    private let places = [1000, 100, 10, 1]
    private let placeNames = ["千", "百", "十", "個"]
    private let fanRadius: CGFloat = 95
    private let centerRadius: CGFloat = 26
    private var value: Int { Int(amount) ?? 0 }

    private func digit(at index: Int) -> Int { (value / places[index]) % 10 }

    private func setDigit(_ digit: Int, at index: Int) {
        let current = digit(at: index)
        let next = max(0, min(value + (digit - current) * places[index], 999_999_999))
        amount = next == 0 ? "" : String(next)
    }

    var body: some View {
        GeometryReader { geo in
            let cell = geo.size.width / 4
            ZStack {
                HStack(spacing: 8) {
                    ForEach(0..<4, id: \.self) { i in
                        VStack(spacing: 2) {
                            Text("\(digit(at: i))")
                                .font(SMKFont.heading(19))
                                .foregroundStyle(value == 0 ? SMKColor.inkMuted : SMKColor.ink)
                                .frame(width: cell - 8, height: 44)
                                .background(activeDial == i ? SMKColor.yellow : SMKColor.card, in: Circle())
                                .overlay(Circle().stroke(SMKColor.ink, lineWidth: 1.5))
                            Text(placeNames[i]).font(SMKFont.caption(11)).foregroundStyle(SMKColor.inkMuted)
                        }
                    }
                }
                if let activeDial {
                    digitFan(center: CGPoint(x: cell * (CGFloat(activeDial) + 0.5), y: 22), dial: activeDial)
                }
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { gesture in
                        if activeDial == nil {
                            activeDial = min(max(Int(gesture.startLocation.x / cell), 0), 3)
                        }
                        guard let dial = activeDial else { return }
                        let center = CGPoint(x: cell * (CGFloat(dial) + 0.5), y: 22)
                        let dx = gesture.location.x - center.x
                        let dy = gesture.location.y - center.y
                        let radius = (dx * dx + dy * dy).squareRoot()
                        let next: Int?
                        if radius < centerRadius || radius > fanRadius + 32 {
                            next = nil // 中間或太遠:放開取消
                        } else {
                            var angle = atan2(dy, dx) * 180 / .pi + 90 // 0°=正上方,順時針
                            if angle < 0 { angle += 360 }
                            next = Int(angle / 36) % 10
                        }
                        if next != activeDigit {
                            activeDigit = next
                            if next != nil { UISelectionFeedbackGenerator().selectionChanged() }
                        }
                    }
                    .onEnded { _ in
                        if let dial = activeDial, let digit = activeDigit {
                            setDigit(digit, at: dial)
                            UINotificationFeedbackGenerator().notificationOccurred(.success)
                        }
                        activeDial = nil
                        activeDigit = nil
                    }
            )
        }
        .frame(height: 64)
        .zIndex(activeDial == nil ? 0 : 1)
        .accessibilityElement(children: .contain)
    }

    /// 0-9 十個扇區,0 在正上方、順時針排;中間顯示位數名。
    private func digitFan(center: CGPoint, dial: Int) -> some View {
        ZStack {
            ForEach(0..<10, id: \.self) { digit in
                let start = Angle.degrees(Double(digit) * 36 - 90)
                let end = Angle.degrees(Double(digit + 1) * 36 - 90)
                Path { path in
                    path.move(to: center)
                    path.addArc(center: center, radius: fanRadius, startAngle: start, endAngle: end, clockwise: false)
                    path.closeSubpath()
                }
                .fill(activeDigit == digit ? SMKColor.coral : SMKColor.card)
                Path { path in
                    path.move(to: center)
                    path.addArc(center: center, radius: fanRadius, startAngle: start, endAngle: end, clockwise: false)
                    path.closeSubpath()
                }
                .stroke(SMKColor.ink, lineWidth: 1.5)
                let mid = (Double(digit) * 36 - 90 + 18) * .pi / 180
                Text("\(digit)")
                    .font(SMKFont.body(15, weight: .bold))
                    .foregroundStyle(activeDigit == digit ? .white : SMKColor.ink)
                    .position(x: center.x + cos(mid) * 66, y: center.y + sin(mid) * 66)
            }
            Circle()
                .fill(SMKColor.yellow)
                .frame(width: centerRadius * 2, height: centerRadius * 2)
                .overlay(Circle().stroke(SMKColor.ink, lineWidth: 1.5))
                .position(center)
            Text(placeNames[dial])
                .font(SMKFont.body(13, weight: .bold))
                .position(center)
        }
        .shadow(color: SMKColor.shadow, radius: 0, x: 3, y: 4)
        .allowsHitTesting(false)
    }
}

// MARK: - 手勢記帳：輸入金額後，滑過分類放開（或點一下）就存入
struct SwipeExpenseCard: View {
    @EnvironmentObject private var store: LocalStore
    @State private var amount = ""
    @State private var highlighted: Int?
    @State private var savedLabel: String?
    @State private var hint: String?
    @FocusState private var amountFocused: Bool

    private let columns = 6
    private var rows: Int { (orderedCategories.count + columns - 1) / columns }
    private var value: Int? { Expense.validAmount(amount) }
    private var orderedCategories: [ExpenseCategory] {
        guard let frequent = UserPreferences.load().quickExpenseCategory else { return ExpenseCategory.allCases }
        return [frequent] + ExpenseCategory.allCases.filter { $0 != frequent }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("滑一下，記一筆").font(SMKFont.heading(16))
            HStack(spacing: 10) {
                Text("NT$").font(SMKFont.heading(15))
                TextField("金額", text: $amount)
                    .font(SMKFont.heading(22))
                    .keyboardType(.numberPad)
                    .focused($amountFocused)
                    .accessibilityLabel("金額，台幣整數")
                    .onChange(of: amount) { _, _ in savedLabel = nil; hint = nil }
            }
            .padding(.horizontal, 12).frame(minHeight: 48)
            .background(SMKColor.card, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(SMKColor.ink, lineWidth: 1.5))
            AmountDialRow(amount: $amount)
                .onChange(of: amount) { _, _ in savedLabel = nil; hint = nil }
            gestureGrid
            Text("金額按住位數滑到數字放開；超過 9999 直接打字。然後滑到分類放開（或點一下）就存入。")
                .font(SMKFont.caption()).foregroundStyle(SMKColor.inkMuted)
            if let hint {
                Text(hint).font(SMKFont.caption()).foregroundStyle(SMKColor.coral)
            }
            if let savedLabel {
                Label(savedLabel, systemImage: "checkmark.circle.fill")
                    .font(SMKFont.body(14, weight: .semibold)).foregroundStyle(SMKColor.coral)
            }
        }
        .padding(14).hardCard()
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("完成") { amountFocused = false }
            }
        }
    }

    private var gestureGrid: some View {
        let cellHeight: CGFloat = 52
        return GeometryReader { geo in
            let cellWidth = geo.size.width / CGFloat(columns)
            VStack(spacing: 4) {
                ForEach(0..<rows, id: \.self) { row in
                    HStack(spacing: 4) {
                        ForEach(0..<columns, id: \.self) { col in
                            let index = row * columns + col
                            if index < orderedCategories.count {
                                let cat = orderedCategories[index]
                                VStack(spacing: 2) {
                                    Image(systemName: cat.icon).font(.system(size: 15))
                                    Text(cat.rawValue).font(SMKFont.caption(11)).lineLimit(1)
                                }
                                .frame(width: cellWidth - 4, height: cellHeight)
                                .background(highlighted == index ? SMKColor.yellow : SMKColor.card,
                                            in: RoundedRectangle(cornerRadius: 9))
                                .overlay(RoundedRectangle(cornerRadius: 9).stroke(SMKColor.ink, lineWidth: 1))
                                .accessibilityLabel(cat.rawValue)
                            }
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { gesture in
                        let col = Int(gesture.location.x / cellWidth)
                        let row = Int(gesture.location.y / (cellHeight + 4))
                        let index = row * columns + col
                        let next = (0..<orderedCategories.count).contains(index) ? index : nil
                        if next != highlighted {
                            highlighted = next
                            if next != nil { UISelectionFeedbackGenerator().selectionChanged() }
                        }
                    }
                    .onEnded { _ in
                        if let highlighted { save(orderedCategories[highlighted]) }
                        highlighted = nil
                    }
            )
        }
        .frame(height: CGFloat(rows) * (cellHeight + 4) - 4)
    }

    private func save(_ category: ExpenseCategory) {
        guard let value else {
            hint = "先輸入金額。"
            return
        }
        if store.save(Expense(amount: value, category: category, note: "")) {
            savedLabel = "已存 NT$\(value.formatted()) · \(category.rawValue)"
            hint = nil
            amount = ""
            amountFocused = false
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            AudioServicesPlaySystemSound(SystemSoundID(1013)) // 系統叮聲
        } else {
            hint = "沒有存成功，請再試一次。"
        }
    }
}
