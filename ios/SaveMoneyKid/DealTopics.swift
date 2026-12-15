import SwiftUI

// MARK: - 逛好康主題入口（全部接正式商品 API 資料，無範例內容）
enum DealTopic: String, CaseIterable, Codable, Identifiable {
    case campaigns = "優惠活動"
    case drops = "降價排行"
    case lows = "歷史低點"
    case calendar = "好康日曆"
    case newest = "最新收錄"
    var id: String { rawValue }
    var subtitle: String {
        switch self {
        case .campaigns: return "依酷澎活動分類逛"
        case .drops: return "較 30 天高點降最多"
        case .lows: return "現在就是紀錄最低價"
        case .calendar: return "按日期看價格變動"
        case .newest: return "近期新收錄的商品"
        }
    }
    var icon: String {
        switch self {
        case .campaigns: return "gift"
        case .drops: return "arrow.down.right"
        case .lows: return "chart.line.downtrend.xyaxis"
        case .calendar: return "calendar"
        case .newest: return "sparkle"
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

struct DealTopicView: View {
    let topic: DealTopic
    @EnvironmentObject private var catalog: CatalogStore
    @State private var campaign: String?
    @State private var selectedDay: Int?

    private var campaigns: [String] {
        let counts = catalog.products.reduce(into: [String: Int]()) { $0[$1.category, default: 0] += 1 }
        return counts.sorted { $0.value == $1.value ? $0.key < $1.key : $0.value > $1.value }.map(\.key)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 15) {
                Text("商品與價格每小時由本站同步，實際以酷澎頁面為準。")
                    .font(SMKFont.caption(13)).frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12).hardCard(fill: SMKColor.peach)
                switch topic {
                case .campaigns: campaignView
                case .drops:
                    productList(catalog.products.filter { $0.dropFromHighPercent > 0 }
                        .sorted { $0.dropFromHighPercent > $1.dropFromHighPercent },
                        emptyText: "目前沒有低於 30 天高點的商品。")
                case .lows:
                    productList(catalog.products.filter(\.isHistoryLow)
                        .sorted { $0.price < $1.price },
                        emptyText: "目前沒有處於歷史低點的商品。")
                case .calendar: calendarView
                case .newest:
                    productList(catalog.products.filter(\.isNew)
                        .sorted { ($0.lastPriceCheckedAt ?? .distantPast) > ($1.lastPriceCheckedAt ?? .distantPast) },
                        emptyText: "目前沒有新收錄的商品。")
                }
            }
            .foregroundStyle(SMKColor.ink)
            .padding(16).padding(.bottom, 24)
        }
        .background(SMKColor.paper.ignoresSafeArea())
        .navigationTitle(topic.rawValue).navigationBarTitleDisplayMode(.inline)
        .catalogShortcuts()
    }

    private var campaignView: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("選一個活動").font(SMKFont.heading(18))
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 8)], spacing: 8) {
                ForEach(campaigns, id: \.self) { name in
                    Button { campaign = campaign == name ? nil : name } label: {
                        Text(name).font(SMKFont.body(13, weight: .semibold)).lineLimit(2)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(campaign == name ? SMKColor.yellow : SMKColor.card, in: RoundedRectangle(cornerRadius: 10))
                            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(SMKColor.ink, lineWidth: 1.5))
                    }.buttonStyle(.plain)
                        .accessibilityAddTraits(campaign == name ? .isSelected : [])
                }
            }
            if let campaign {
                productList(catalog.products.filter { $0.category == campaign },
                            emptyText: "這個活動目前沒有商品。")
            }
        }
    }

    private var calendarView: some View {
        let calendar = Calendar.current
        let month = Date()
        let days = calendar.range(of: .day, in: .month, for: month)?.count ?? 30
        let firstWeekday = calendar.component(.weekday, from: calendar.date(from: calendar.dateComponents([.year, .month], from: month)) ?? month)
        let eventDays: Set<Int> = Set(catalog.products.flatMap { product in
            product.priceEvents.compactMap { event in
                calendar.isDate(event.date, equalTo: month, toGranularity: .month)
                    ? calendar.component(.day, from: event.date) : nil
            }
        })
        return VStack(alignment: .leading, spacing: 13) {
            Text(month, format: .dateTime.year().month()).font(SMKFont.heading(18))
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(minimum: 18), spacing: 2), count: 7), spacing: 3) {
                ForEach(["日", "一", "二", "三", "四", "五", "六"], id: \.self) { Text($0).font(SMKFont.caption()) }
                ForEach(0..<(firstWeekday - 1), id: \.self) { _ in
                    Color.clear.frame(height: 40).accessibilityHidden(true)
                }
                ForEach(1...days, id: \.self) { date in
                    let hasEvent = eventDays.contains(date)
                    Button { selectedDay = date } label: {
                        Text("\(date)").font(SMKFont.caption(14))
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(selectedDay == date ? SMKColor.yellow : (hasEvent ? SMKColor.peach : .clear),
                                        in: RoundedRectangle(cornerRadius: 8))
                    }.buttonStyle(.plain)
                        .accessibilityLabel(hasEvent ? "\(date) 日，有價格紀錄" : "\(date) 日")
                        .accessibilityAddTraits(selectedDay == date ? .isSelected : [])
                }
            }
            Text("有底色的日期有價格紀錄。黃色是目前選取的日期。")
                .font(SMKFont.caption()).foregroundStyle(SMKColor.inkMuted)
            if let selectedDay {
                Text("\(selectedDay) 日的價格紀錄").font(SMKFont.heading(17))
                let matches = catalog.products.filter { product in
                    product.priceEvents.contains { calendar.component(.day, from: $0.date) == selectedDay && calendar.isDate($0.date, equalTo: month, toGranularity: .month) }
                }
                if matches.isEmpty { Text("這天沒有價格紀錄。") }
                ForEach(matches) { product in
                    let dayEvents = product.priceEvents.filter { calendar.component(.day, from: $0.date) == selectedDay }
                    NavigationLink(value: product) {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(product.name).font(SMKFont.body(14, weight: .bold)).lineLimit(2)
                                Text(product.category).font(SMKFont.caption()).foregroundStyle(SMKColor.inkMuted)
                            }
                            Spacer(minLength: 8)
                            if let latest = dayEvents.last {
                                Text("NT$\(latest.price.formatted())").font(SMKFont.body(14, weight: .bold))
                                    .foregroundStyle(SMKColor.coral)
                            }
                        }.frame(minHeight: 44).padding(.horizontal, 11).hardCard(radius: 12)
                    }.buttonStyle(.plain)
                }
            } else {
                Text("點一個日期看當天的價格紀錄。").font(SMKFont.caption(13)).foregroundStyle(SMKColor.inkMuted)
            }
        }
    }

    private func productList(_ products: [Product], emptyText: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("\(products.count) 項商品").font(SMKFont.caption()).foregroundStyle(SMKColor.inkMuted)
            if products.isEmpty { Text(emptyText).font(SMKFont.body(15, weight: .semibold)) }
            ForEach(products) { product in
                NavigationLink(value: product) { ProductCard(product: product) }.buttonStyle(.plain)
            }
        }
    }
}
