import SwiftUI

enum DealTopic: String, CaseIterable, Codable, Identifiable {
    case campaigns = "優惠活動", outings = "吃喝玩樂", calendar = "好康日曆"
    case guide = "攻略教學", expiring = "快到期專區"
    var id: String { rawValue }
    var subtitle: String {
        switch self {
        case .campaigns: return "折扣碼、買一送一"
        case .outings: return "外送、餐飲與玩樂"
        case .calendar: return "按日期看優惠"
        case .guide: return "看條件與使用方式"
        case .expiring: return "先看最早到期的"
        }
    }
    var icon: String {
        switch self {
        case .campaigns: return "gift"
        case .outings: return "fork.knife"
        case .calendar: return "calendar"
        case .guide: return "book"
        case .expiring: return "clock"
        }
    }
}

struct DealTopicEntries: View {
    var preferred: DealTopic? = nil
    private var ordered: [DealTopic] {
        guard let preferred else { return DealTopic.allCases }
        return [preferred] + DealTopic.allCases.filter { $0 != preferred }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("今天想逛什麼？").font(SMKFont.heading(21))
            Text("選一個類型，或往下滑看商品。")
                .font(SMKFont.caption(13)).foregroundStyle(SMKColor.inkMuted)
            ForEach(ordered) { topic in
                NavigationLink(value: topic) {
                    HStack(spacing: 11) {
                        Image(systemName: topic.icon)
                            .frame(width: 34, height: 34)
                            .background(SMKColor.yellow, in: RoundedRectangle(cornerRadius: 8))
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(topic.rawValue).font(SMKFont.body(16, weight: .bold))
                            Text(topic.subtitle).font(SMKFont.caption()).foregroundStyle(SMKColor.inkMuted)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").font(.system(size: 13)).accessibilityHidden(true)
                    }
                    .frame(minHeight: 44).padding(.horizontal, 11)
                    .padding(.vertical, 4).hardCard(radius: 12)
                }.buttonStyle(.plain)
            }
        }
    }
}

private struct SampleOffer: Identifiable {
    var id: String { title }
    let title: String
    let category: String
    let format: String
    let detail: String
    let endDay: Int

    static let sample = [
        SampleOffer(title: "指定飲品買一送一", category: "餐飲", format: "買一送一", detail: "示意：同品項、同尺寸；每人限用一組。", endDay: 12),
        SampleOffer(title: "晚餐外送滿額折抵", category: "外送", format: "折扣碼", detail: "示意：限指定店家與時段，運費另計。沒有可使用的折扣碼。", endDay: 14),
        SampleOffer(title: "展覽早鳥票", category: "玩樂", format: "限時檔期", detail: "示意：指定場次及入場日期，名額有限。", endDay: 16)
    ]
}

struct DealTopicView: View {
    let topic: DealTopic
    @State private var day = 12
    @State private var outing = "全部"

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 15) {
                Label("活動、條件與日期為範例，沒有可領取或使用的優惠。", systemImage: "info.circle")
                    .font(SMKFont.caption(13)).frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12).hardCard(fill: SMKColor.peach)
                switch topic {
                case .campaigns:
                    ForEach(SampleOffer.sample) { offer in card(offer, tag: offer.format) }
                case .outings:
                    Picker("類型", selection: $outing) {
                        ForEach(["全部", "外送", "餐飲", "玩樂"], id: \.self) { Text($0).tag($0) }
                    }.pickerStyle(.segmented)
                    ForEach(SampleOffer.sample.filter { outing == "全部" || $0.category == outing }) { offer in
                        card(offer, tag: offer.category)
                    }
                case .calendar:
                    calendar
                case .guide:
                    guide
                case .expiring:
                    Text("依示意截止時間排序").font(SMKFont.heading(18))
                    ForEach(SampleOffer.sample.sorted { $0.endDay < $1.endDay }) { offer in
                        card(offer, tag: offer.category, deadline: true)
                    }
                }
            }
            .foregroundStyle(SMKColor.ink)
            .padding(16).padding(.bottom, 24)
        }
        .background(SMKColor.paper.ignoresSafeArea())
        .navigationTitle(topic.rawValue).navigationBarTitleDisplayMode(.inline)
        .catalogShortcuts()
    }

    private func card(_ offer: SampleOffer, tag: String, deadline: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(tag).font(SMKFont.caption(13)).foregroundStyle(SMKColor.coral)
            Text(offer.title).font(SMKFont.heading(18))
            Text(offer.detail).font(SMKFont.body(14)).foregroundStyle(SMKColor.inkMuted)
            if deadline {
                Text("示意期限：\(offer.endDay) 日 23:59").font(SMKFont.caption(13)).foregroundStyle(SMKColor.coral)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(14).hardCard()
    }

    private var calendar: some View {
        VStack(alignment: .leading, spacing: 13) {
            Text("示意月份").font(SMKFont.heading(18))
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(minimum: 18), spacing: 2), count: 7), spacing: 3) {
                ForEach(["日", "一", "二", "三", "四", "五", "六"], id: \.self) { Text($0).font(SMKFont.caption()) }
                ForEach(-1...30, id: \.self) { date in
                    if date < 1 {
                        Color.clear.frame(height: 40).accessibilityHidden(true)
                    } else {
                        let hasOffer = SampleOffer.sample.contains { $0.endDay == date }
                        Button { day = date } label: {
                            Text("\(date)").font(SMKFont.caption(14))
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .background(day == date ? SMKColor.yellow : (hasOffer ? SMKColor.peach : .clear), in: RoundedRectangle(cornerRadius: 8))
                        }.buttonStyle(.plain)
                            .accessibilityLabel(hasOffer ? "\(date) 日，有範例優惠到期" : "\(date) 日")
                            .accessibilityAddTraits(day == date ? .isSelected : [])
                    }
                }
            }
            Text("有底色的日期有範例活動到期。黃色是目前選取的日期。")
                .font(SMKFont.caption()).foregroundStyle(SMKColor.inkMuted)
            Text("\(day) 日到期").font(SMKFont.heading(17))
            let matches = SampleOffer.sample.filter { $0.endDay == day }
            if matches.isEmpty { Text("這天沒有範例活動到期。") }
            ForEach(matches) { offer in card(offer, tag: offer.category) }
        }
    }

    private var guide: some View {
        VStack(alignment: .leading, spacing: 13) {
            Text("信用卡回饋怎麼登錄？").font(SMKFont.heading(21))
            Text("各銀行規則不同，消費前請以活動辦法為準。這裡不會要求輸入卡號。")
                .font(SMKFont.body(14))
            step("1. 確認資格", "核對卡別、通路、最低金額與名額限制。")
            step("2. 到發卡機構登錄", "由發卡機構的官方網站或 App 登錄。")
            step("3. 核對回饋", "消費後確認交易是否符合條件，以及回饋何時入帳。")
        }.frame(maxWidth: .infinity, alignment: .leading).padding(14).hardCard()
    }

    private func step(_ title: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(SMKFont.heading(16))
            Text(detail).font(SMKFont.body(14)).foregroundStyle(SMKColor.inkMuted)
        }
    }
}
