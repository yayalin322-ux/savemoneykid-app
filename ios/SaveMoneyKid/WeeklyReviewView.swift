import SwiftUI
import UIKit

// MARK: - 動畫回顧:IG 限動式多段播放(週/月/年),點右跳下一段、點左回上一段、左右滑切換,
// 頂部分段進度條、每段自動播放;每段都能分享成 9:16 直式圖片(IG 限動 / LINE)。
// 記帳資料只存在本機;分享由使用者在系統分享表自己選去向,App 不外傳。

/// 一段期間的統計數字。
struct PeriodSummary {
    let period: LedgerView.ExpensePeriod
    let interval: DateInterval
    let total: Int
    let count: Int
    let averageLabel: String   // 週/月=日均,年=月均
    let averageValue: Int
    let topCategories: [(name: String, amount: Int)]
    let topExpenses: [Expense]
    let mostFrequent: (name: String, count: Int)?
    let biggestDay: (label: String, amount: Int)?
    let biggest: Expense?
    let previousTotal: Int?

    var cardTitle: String {
        switch period { case .week: return "每週回顧"; case .month: return "每月回顧"; case .year: return "每年回顧" }
    }
    var spentTitle: String {
        switch period { case .week: return "這週花了"; case .month: return "這個月花了"; case .year: return "這一年花了" }
    }
    var comparisonUnit: String {
        switch period { case .week: return "上週"; case .month: return "上月"; case .year: return "去年" }
    }
    var nextUnit: String {
        switch period { case .week: return "下週"; case .month: return "下個月"; case .year: return "明年" }
    }
    var comparisonPercent: Int? {
        guard let previousTotal, previousTotal > 0 else { return nil }
        return Int((Double(total) / Double(previousTotal) - 1) * 100)
    }
    var rangeText: String {
        switch period {
        case .week:
            let end = interval.end.addingTimeInterval(-86400)
            return "\(interval.start.formatted(.dateTime.month().day())) – \(end.formatted(.dateTime.month().day()))"
        case .month: return interval.start.formatted(.dateTime.year().month())
        case .year:  return interval.start.formatted(.dateTime.year())
        }
    }

    init(period: LedgerView.ExpensePeriod, entries: [Expense], all: [Expense], interval: DateInterval) {
        self.period = period
        self.interval = interval
        total = entries.reduce(0) { $0 + $1.amount }
        count = entries.count
        let cal = Calendar.current
        if period == .year {
            let elapsed = cal.dateComponents([.month], from: interval.start, to: min(interval.end, .now)).month ?? 0
            averageLabel = "月均"; averageValue = total / max(elapsed + 1, 1)
        } else {
            let elapsed = cal.dateComponents([.day], from: cal.startOfDay(for: interval.start),
                                             to: cal.startOfDay(for: min(interval.end, .now))).day ?? 0
            averageLabel = "日均"; averageValue = total / max(elapsed + 1, 1)
        }
        let byCategory = entries.reduce(into: [ExpenseCategory: Int]()) { $0[$1.category, default: 0] += $1.amount }
        topCategories = byCategory.sorted { $0.value > $1.value }.prefix(3).map { ($0.key.rawValue, $0.value) }
        topExpenses = entries.sorted { $0.amount > $1.amount }.prefix(3).map { $0 }
        biggest = topExpenses.first
        let byCount = entries.reduce(into: [ExpenseCategory: Int]()) { $0[$1.category, default: 0] += 1 }
        mostFrequent = byCount.max { $0.value < $1.value }.map { ($0.key.rawValue, $0.value) }
        let byDay = entries.reduce(into: [Date: Int]()) { result, entry in
            result[cal.startOfDay(for: entry.date), default: 0] += entry.amount
        }
        biggestDay = byDay.max { $0.value < $1.value }
            .map { ($0.key.formatted(.dateTime.month().day()), $0.value) }
        if let previousBase = cal.date(byAdding: period.component, value: -1, to: interval.start),
           let previous = cal.dateInterval(of: period.component, for: previousBase) {
            let previousSum = all.filter { previous.contains($0.date) }.reduce(0) { $0 + $1.amount }
            previousTotal = previousSum > 0 ? previousSum : nil
        } else {
            previousTotal = nil
        }
    }
}

// MARK: 單一頁(段)的資料
struct ReviewSegment: Identifiable {
    enum Style { case cover, number, bars, bar, expense, note, finale }
    let id = UUID()
    let style: Style
    let label: String
    let headline: String
    let sub: String
    var bars: [(name: String, ratio: Double, value: String)] = []
    var fill: Color = SMKColor.card
}

/// 依統計組出約 15 頁有意義的內容;資料不足的頁會自動略過。
enum ReviewSegments {
    /// 各分類的省錢小提醒(依本期花最多的分類選一句)。
    private static let tips: [String: String] = [
        "早餐": "早餐自己帶,一週就能省下一餐。",
        "午餐": "便當換成自煮或員工餐,差距很可觀。",
        "晚餐": "晚餐外食少一次,月底就多一筆存款。",
        "飲料": "手搖飲改自備水壺,一個月差好幾百。",
        "點心": "點心前先喝水等十分鐘,常常就不買了。",
        "其他飲食": "聚餐前先定預算,吃好玩好不失控。",
        "車資": "短程走路或騎車,車資變零還運動。",
        "旅遊": "旅遊先存專款,玩起來才不心痛。",
        "通訊": "檢查資費方案,常常有更便宜的選擇。",
        "購物": "想買先放購物車三天,衝動會自己退燒。",
        "日用品": "日用品趁檔期補貨,別原價臨時買。",
        "居家": "居家大筆支出先比價,价差常常嚇人。",
        "娛樂": "娛樂設個月額度,玩得開心也安心。",
        "醫療": "保健品先看需不需要,別被廣告推著買。",
        "教育": "課程先試聽再買,學得完才算省。",
        "人情": "人情支出編固定額度,心意不縮水。",
        "投資": "投資先留緊急預備金,步伐更穩。",
        "其他": "雜支最能藏錢,記下來就贏一半。"
    ]

    static func build(_ s: PeriodSummary) -> [ReviewSegment] {
        var list: [ReviewSegment] = []
        list.append(ReviewSegment(style: .cover, label: "省錢屁孩日記",
                                  headline: s.cardTitle, sub: s.rangeText, fill: SMKColor.yellow))
        list.append(ReviewSegment(style: .number, label: s.spentTitle,
                                  headline: "NT$\(s.total.formatted())",
                                  sub: "共 \(s.count) 筆紀錄", fill: SMKColor.card))
        list.append(ReviewSegment(style: .number, label: "記帳次數",
                                  headline: "\(s.count) 筆",
                                  sub: "每一筆都算數", fill: SMKColor.card))
        list.append(ReviewSegment(style: .number, label: "平均消費",
                                  headline: "\(s.averageLabel) NT$\(s.averageValue.formatted())",
                                  sub: "看平均,抓節奏", fill: SMKColor.card))
        if let change = s.comparisonPercent {
            let down = change <= 0
            list.append(ReviewSegment(style: .number, label: "跟\(s.comparisonUnit)比",
                                      headline: down ? "少花 \(abs(change))%" : "多花 \(change)%",
                                      sub: down ? "有進步,繼續保持" : "下期一起拉回來",
                                      fill: down ? SMKColor.yellow : SMKColor.peach))
        } else {
            list.append(ReviewSegment(style: .note, label: "跟\(s.comparisonUnit)比",
                                      headline: "第一期回顧",
                                      sub: "\(s.comparisonUnit)沒有紀錄,從這期開始累積", fill: SMKColor.card))
        }
        if !s.topCategories.isEmpty {
            list.append(ReviewSegment(style: .bars, label: "花在哪",
                                      headline: "前 \(s.topCategories.count) 名分類",
                                      sub: "佔比一目了然",
                                      bars: s.topCategories.map {
                                          ($0.name, s.total > 0 ? Double($0.amount) / Double(s.total) : 0,
                                           "NT$\($0.amount.formatted())")
                                      }, fill: SMKColor.card))
            for (index, item) in s.topCategories.enumerated() {
                let percent = s.total > 0 ? Int(Double(item.amount) / Double(s.total) * 100) : 0
                list.append(ReviewSegment(style: .bar, label: "第 \(index + 1) 名分類",
                                          headline: item.name,
                                          sub: "NT$\(item.amount.formatted()) · 佔 \(percent)%",
                                          bars: [(item.name, s.total > 0 ? Double(item.amount) / Double(s.total) : 0, "")],
                                          fill: SMKColor.peach))
            }
        }
        let ordinals = ["最大一筆", "第二大筆", "第三大筆"]
        for (index, entry) in s.topExpenses.enumerated() {
            let name = entry.subcategory.map { "\(entry.category.rawValue) · \($0)" } ?? entry.category.rawValue
            list.append(ReviewSegment(style: .expense, label: ordinals[index],
                                      headline: "NT$\(entry.amount.formatted())",
                                      sub: "\(name) · \(entry.date.formatted(.dateTime.month().day()))",
                                      fill: SMKColor.card))
        }
        if let frequent = s.mostFrequent, frequent.count > 1 {
            list.append(ReviewSegment(style: .note, label: "消費習慣",
                                      headline: "最常記「\(frequent.name)」",
                                      sub: "這段記了 \(frequent.count) 次", fill: SMKColor.card))
        }
        if let day = s.biggestDay {
            list.append(ReviewSegment(style: .note, label: "消費習慣",
                                      headline: "\(day.label) 花最多",
                                      sub: "那天共 NT$\(day.amount.formatted())", fill: SMKColor.card))
        }
        if let top = s.topCategories.first, let tip = tips[top.name] {
            list.append(ReviewSegment(style: .note, label: "省錢小提醒",
                                      headline: top.name, sub: tip, fill: SMKColor.yellow))
        }
        list.append(ReviewSegment(style: .finale, label: "省錢屁孩日記",
                                  headline: "繼續記,\(s.nextUnit)再看",
                                  sub: "每一筆都只存在你的手機裡", fill: SMKColor.yellow))
        return list
    }
}

// MARK: 單頁畫面(播放中與分享圖共用)
struct ReviewSegmentView: View {
    let segment: ReviewSegment

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(segment.label).font(SMKFont.heading(15)).foregroundStyle(SMKColor.inkMuted)
            Spacer()
            Text(segment.headline)
                .font(segment.style == .number || segment.style == .expense ? SMKFont.title(44) : SMKFont.title(34))
                .foregroundStyle(SMKColor.ink)
                .minimumScaleFactor(0.5).lineLimit(2)
            if !segment.bars.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(Array(segment.bars.enumerated()), id: \.offset) { index, bar in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                if !bar.name.isEmpty { Text(bar.name).font(SMKFont.body(14, weight: .bold)) }
                                Spacer()
                                if !bar.value.isEmpty { Text(bar.value).font(SMKFont.caption(13)) }
                            }
                            GeometryReader { geo in
                                RoundedRectangle(cornerRadius: 6)
                                    .fill(SMKColor.coral)
                                    .frame(width: geo.size.width * min(max(bar.ratio, 0), 1))
                                    .overlay(alignment: .leading) {
                                        RoundedRectangle(cornerRadius: 6).stroke(SMKColor.ink, lineWidth: 1.5)
                                            .frame(width: geo.size.width * min(max(bar.ratio, 0), 1))
                                    }
                            }
                            .frame(height: 14)
                        }
                        .padding(.top, index == 0 ? 16 : 0)
                    }
                }
            }
            Text(segment.sub).font(SMKFont.body(15)).foregroundStyle(SMKColor.inkMuted)
                .padding(.top, 14)
            Spacer()
            Text("省錢屁孩日記 · 金額只存在你的手機")
                .font(SMKFont.caption(12)).foregroundStyle(SMKColor.inkMuted)
                .frame(maxWidth: .infinity)
        }
        .foregroundStyle(SMKColor.ink)
        .padding(24)
        .background(segment.fill)
    }
}

// MARK: 限動式播放器
struct PeriodReviewView: View {
    let summary: PeriodSummary
    @Environment(\.dismiss) private var dismiss
    @State private var segments: [ReviewSegment] = []
    @State private var index = 0
    @State private var progress: Double = 0
    @State private var paused = false
    @State private var shareImage: ShareImage?

    private let holdSeconds: Double = 4
    private let ticker = Timer.publish(every: 0.05, on: .main, in: .common).autoconnect()

    var body: some View {
        ZStack {
            SMKColor.paper.ignoresSafeArea()
            VStack(spacing: 12) {
                progressBar
                storyCard
                controls
            }
            .padding(.horizontal, 16).padding(.vertical, 10)
        }
        .onAppear { segments = ReviewSegments.build(summary) }
        .onReceive(ticker) { _ in
            guard !paused, !segments.isEmpty, shareImage == nil else { return }
            progress += 0.05 / holdSeconds
            if progress >= 1 { advance() }
        }
        .sheet(item: $shareImage) { item in
            ActivityView(items: [item.image]) { shareImage = nil }
        }
    }

    // 頂部分段進度條
    private var progressBar: some View {
        HStack(spacing: 4) {
            ForEach(segments.indices, id: \.self) { i in
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(SMKColor.muted)
                        Capsule().fill(SMKColor.ink)
                            .frame(width: geo.size.width * (i < index ? 1 : i == index ? min(max(progress, 0), 1) : 0))
                    }
                }
                .frame(height: 4)
            }
        }
        .accessibilityHidden(true)
    }

    private var storyCard: some View {
        ZStack {
            if segments.indices.contains(index) {
                ReviewSegmentView(segment: segments[index])
                    .id(segments[index].id)
                    .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                            removal: .move(edge: .leading).combined(with: .opacity)))
            }
            // 左右點按區
            HStack(spacing: 0) {
                Color.clear.contentShape(Rectangle())
                    .onTapGesture { back() }
                Color.clear.contentShape(Rectangle())
                    .onTapGesture { advance() }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(SMKColor.ink, lineWidth: 2))
        .shadow(color: SMKColor.shadow, radius: 0, x: 4, y: 5)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .gesture(
            DragGesture(minimumDistance: 24)
                .onChanged { _ in paused = true }
                .onEnded { value in
                    paused = false
                    if value.translation.width < -50 { advance() }
                    else if value.translation.width > 50 { back() }
                }
        )
        .onLongPressGesture(minimumDuration: 0.25, pressing: { paused = $0 }) {}
    }

    private var controls: some View {
        VStack(spacing: 4) {
            Button { shareCurrent() } label: {
                Label("分享這段成圖片", systemImage: "square.and.arrow.up")
            }
            .buttonStyle(HardButtonStyle())
            HStack {
                Text("點左回上段 · 點右跳下段 · 左右滑也可以")
                    .font(SMKFont.caption(12)).foregroundStyle(SMKColor.inkMuted)
                Spacer()
                Button("關閉") { dismiss() }
                    .font(SMKFont.body(15, weight: .semibold)).frame(minWidth: 44, minHeight: 44)
            }
        }
    }

    private func advance() {
        if index < segments.count - 1 {
            withAnimation(.smkSpring) { index += 1; progress = 0 }
        } else {
            progress = 1 // 最後一段播完就停住
            paused = true
        }
    }

    private func back() {
        withAnimation(.smkSpring) { index = max(index - 1, 0); progress = 0 }
    }

    /// 把目前這段輸出成 1080×1920(9:16)直式圖。
    @MainActor
    private func shareCurrent() {
        guard segments.indices.contains(index) else { return }
        let card = ReviewSegmentView(segment: segments[index]).frame(width: 360, height: 640)
        let renderer = ImageRenderer(content: card)
        renderer.scale = 3
        shareImage = renderer.uiImage.map(ShareImage.init)
    }
}

/// sheet(item:) 用的分享圖包裝。
struct ShareImage: Identifiable {
    let image: UIImage
    var id: ObjectIdentifier { ObjectIdentifier(image) }
}

// MARK: 系統分享表(可選 IG 限動、LINE 等)
struct ActivityView: UIViewControllerRepresentable {
    let items: [Any]
    var onDone: () -> Void = {}

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let controller = UIActivityViewController(activityItems: items, applicationActivities: nil)
        controller.completionWithItemsHandler = { _, _, _, _ in onDone() }
        return controller
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
