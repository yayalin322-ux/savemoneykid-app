import SwiftUI
import Charts
import UIKit
import AudioToolbox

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
                        DatePicker("日期", selection: $date, in: ...Date(), displayedComponents: .date)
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
        Button(action: showLedger) { Text("看月總覽").fixedSize() }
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
    @State private var monthOffset = 0
    @State private var edit: ExpenseDraft?
    @State private var deleting: Expense?
    private var month: Date { Calendar.current.date(byAdding: .month, value: monthOffset, to: .now) ?? .now }
    private var entries: [Expense] { store.data.expenses(inMonthOf: month) }
    private var total: Int { entries.reduce(0) { $0 + $1.amount } }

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
                    Text("支出明細").font(SMKFont.heading())
                    if entries.isEmpty {
                        Text("這個月還沒有支出紀錄。").foregroundStyle(SMKColor.inkMuted)
                    }
                    ForEach(entries) { entry in
                        HStack(spacing: 4) {
                            Button { edit = ExpenseDraft(entry: entry) } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(entry.category.rawValue).fontWeight(.bold)
                                        Text(entry.date, format: .dateTime.month().day())
                                            .font(SMKFont.caption()).foregroundStyle(SMKColor.inkMuted)
                                        if !entry.note.isEmpty { Text(entry.note).font(SMKFont.caption()).lineLimit(2) }
                                    }
                                    Spacer(minLength: 8)
                                    Text("NT$\(entry.amount.formatted())").fontWeight(.semibold)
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
        .confirmationDialog("要刪除這筆支出嗎？", isPresented: Binding(
            get: { deleting != nil }, set: { if !$0 { deleting = nil } }
        ), titleVisibility: .visible, presenting: deleting) { entry in
            Button("刪除", role: .destructive) { store.removeExpense(entry.id); deleting = nil }
        }
    }

    private var overview: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Button { monthOffset -= 1 } label: { Image(systemName: "chevron.left").frame(width: 44, height: 44) }
                    .accessibilityLabel("上個月")
                Spacer()
                Text(month, format: .dateTime.year().month()).font(SMKFont.heading(17))
                Spacer()
                Button { monthOffset += 1 } label: { Image(systemName: "chevron.right").frame(width: 44, height: 44) }
                    .disabled(monthOffset == 0).accessibilityLabel("下個月")
            }
            Text(monthOffset == 0 ? "本月總覽" : "月總覽").font(SMKFont.heading(16))
            Text("NT$\(total.formatted())").font(SMKFont.title(30)).foregroundStyle(SMKColor.coral)
            let daily = entries.reduce(into: [Int: Int]()) { result, entry in
                result[Calendar.current.component(.day, from: entry.date), default: 0] += entry.amount
            }.sorted { $0.key < $1.key }
            if !daily.isEmpty {
                Text("每日支出").font(SMKFont.heading(15))
                Chart {
                    ForEach(daily, id: \.key) { day, amount in
                        BarMark(x: .value("日", day), y: .value("金額", amount))
                            .foregroundStyle(SMKColor.coral)
                    }
                }
                .frame(height: 140)
                .accessibilityLabel("本月每日支出長條圖")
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
            gestureGrid
            Text("輸入金額後，滑過分類放開（或點一下）就存入。")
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
