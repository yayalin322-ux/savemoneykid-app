import SwiftUI

@MainActor
struct RootView: View {
    @EnvironmentObject private var router: DeepLinkRouter
    @EnvironmentObject private var auth: AuthManager
    @Environment(\.memberScreenAccess) private var memberScreenAccess
    @State private var selection: Tab = .home
    @State private var prefs = UserPreferences.load()
    @State private var toolsPath = NavigationPath()

    enum Tab: Hashable { case home, deals, ledger, settings }
    enum Tool: Hashable {
        case carrier, privacy, terms, feedback, faq, memberProfile, accountDeletion
        case settings(SettingsArea)
    }

    var body: some View {
        TabView(selection: $selection) {
            DashboardView(prefs: prefs, showLedger: { selection = .ledger }, showDeals: { selection = .deals })
                .modifier(LegacyTabSurface())
                .tabItem { Label("首頁", systemImage: selection == .home ? "house.fill" : "house") }.tag(Tab.home)
            DealsView(prefs: prefs)
                .modifier(LegacyTabSurface())
                .tabItem { Label("逛好康", systemImage: selection == .deals ? "bag.fill" : "bag") }.tag(Tab.deals)
            LedgerView()
                .modifier(LegacyTabSurface())
                .tabItem { Label("記帳", systemImage: selection == .ledger ? "list.bullet.rectangle.fill" : "list.bullet.rectangle") }.tag(Tab.ledger)
            tools
                .modifier(LegacyTabSurface())
                .tabItem { Label("設定", systemImage: selection == .settings ? "gearshape.fill" : "gearshape") }.tag(Tab.settings)
        }
        .tint(SMKColor.coral)
        .animation(.springIfEnabled, value: selection)
        .modifier(LiquidGlassTabBehavior())
        .onChange(of: router.pendingDestination, initial: true) { _, destination in
            guard destination == .carrier else { return }
            selection = .settings
            var path = NavigationPath()
            path.append(Tool.carrier)
            toolsPath = path
            router.consume()
        }
    }

    private var tools: some View {
        NavigationStack(path: $toolsPath) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    settingsGroup("個人", SettingsArea.personal)
                    settingsGroup("App 使用", SettingsArea.everyday)
                    VStack(alignment: .leading, spacing: 9) {
                        settingsHeading("資料與工具")
                        VStack(spacing: 0) {
                            ForEach(SettingsArea.resources) { area in
                                if area != SettingsArea.resources.first { Divider().padding(.leading, 54) }
                                settingsLink(area)
                                if area == .data {
                                    Divider().padding(.leading, 54)
                                    NavigationLink(value: Tool.carrier) {
                                        toolLabel("手機載具", detail: "條碼與小工具", icon: "barcode")
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, 12).hardCard()
                    }
                }
                .buttonStyle(.plain)
                .padding(16).padding(.bottom, 24)
            }
            .background(SMKColor.paper.ignoresSafeArea())
            .navigationTitle("設定").navigationBarTitleDisplayMode(.inline)
            .catalogShortcuts()
            .catalogDestinations()
            .navigationDestination(for: Tool.self) { tool in
                switch tool {
                case .carrier: CarrierView().navigationTitle("手機載具").navigationBarTitleDisplayMode(.inline).catalogShortcuts()
                case .settings(let area): SettingsView(area: area, prefs: $prefs).navigationTitle(area.title).navigationBarTitleDisplayMode(.inline).catalogShortcuts()
                case .accountDeletion: memberDeletionDestination.navigationTitle("刪除帳號").navigationBarTitleDisplayMode(.inline)
                case .memberProfile: memberProfileDestination.navigationTitle("基本資料").navigationBarTitleDisplayMode(.inline)
                case .privacy: LegalDocumentView(title: "隱私權政策", text: LegalText.privacy)
                case .terms: LegalDocumentView(title: "服務條款", text: LegalText.terms)
                // 這兩個頁面自己已掛 catalogShortcuts,這裡再掛一次會讓右上角搜尋/購物車變兩組。
                case .feedback: FeedbackView()
                case .faq: FAQView()
                }
            }
        }
    }

    @ViewBuilder private var memberProfileDestination: some View {
        if let access = memberScreenAccess, let identity = auth.memberScreenIdentity {
            ConnectedMemberProfileView(access: access, identity: identity).id(identity.generation)
        } else {
            MemberProfileDraftView()
        }
    }

    @ViewBuilder private var memberDeletionDestination: some View {
        if let access = memberScreenAccess {
            if let identity = auth.memberScreenIdentity {
                ConnectedMemberDeletionView(access: access, identity: identity).id(identity.generation)
            } else {
                AccountDeletionEntryView(status: .signedOut)
            }
        } else {
            AccountDeletionEntryView()
        }
    }

    private func settingsGroup(_ title: String, _ areas: [SettingsArea]) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            settingsHeading(title)
            VStack(spacing: 0) {
                ForEach(areas) { area in
                    if area != areas.first { Divider().padding(.leading, 54) }
                    settingsLink(area)
                }
            }
            .padding(.horizontal, 12).hardCard()
        }
    }

    private func settingsHeading(_ title: String) -> some View {
        Text(title).font(SMKFont.heading(15)).foregroundStyle(SMKColor.inkMuted)
            .padding(.leading, 4).accessibilityAddTraits(.isHeader)
    }

    private func settingsLink(_ area: SettingsArea) -> some View {
        NavigationLink(value: Tool.settings(area)) { toolLabel(area.title, detail: area.detail, icon: area.icon) }
    }

    private func toolLabel(_ title: String, detail: String, icon: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon).font(SMKFont.body(15, weight: .semibold))
                .frame(width: 36, height: 36)
                .background(SMKColor.peach, in: Circle())
                .overlay(Circle().strokeBorder(SMKColor.ink, lineWidth: 1.5))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(SMKFont.heading(16))
                Text(detail).font(SMKFont.caption()).foregroundStyle(SMKColor.inkMuted)
            }
            Spacer(minLength: 6)
            Image(systemName: "chevron.right").font(SMKFont.caption()).foregroundStyle(SMKColor.inkMuted)
                .accessibilityHidden(true)
        }
        .foregroundStyle(SMKColor.ink)
        .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
        .padding(.vertical, 4)
        .contentShape(Rectangle())
    }

}

struct DashboardView: View {
    let prefs: UserPreferences
    let showLedger: () -> Void
    let showDeals: () -> Void
    @EnvironmentObject private var catalog: CatalogStore
    @EnvironmentObject private var events: EventStore

    private var recommended: [Product] {
        guard let kind = HomeRanking.sectionOrder(for: prefs).first else { return [] }
        return Array(HomeRanking.sort(catalog.products, in: kind, prefs: prefs).prefix(2))
    }

    private var upcomingEvents: [SiteEvent] {
        let today = Calendar.current.startOfDay(for: .now)
        return Array(events.events.filter {
            guard let day = $0.date else { return true }
            return day >= today
        }.prefix(3))
    }

    private var topDrops: [Product] {
        Array(catalog.products.filter { $0.dropFromHighPercent > 0 }
            .sorted { $0.dropFromHighPercent > $1.dropFromHighPercent }.prefix(3))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("省錢屁孩日記").font(SMKFont.title(27))
                        Text("開啟 App 就能記一筆，再順手找好康。")
                            .font(SMKFont.body(14)).foregroundStyle(SMKColor.inkMuted)
                    }
                    ExpenseShortcut(showLedger: showLedger)
                    if let goal = prefs.goal {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("你的逛法：\(goal.title)").font(SMKFont.heading(17))
                            Text(goal == .findDeals ? "先看新上架的商品。" : "先看省錢選品。")
                                .font(SMKFont.body(14)).foregroundStyle(SMKColor.inkMuted)
                        }.frame(maxWidth: .infinity, alignment: .leading)
                            .padding(14).hardCard(fill: SMKColor.peach)
                    }
                    HStack {
                        Text(prefs.goal == .findDeals ? "新上架" : "省錢選品")
                            .font(SMKFont.heading(18))
                        Spacer()
                        Button("逛全部", action: showDeals).frame(minHeight: 44)
                    }
                    Text("價格每小時同步，實際以酷澎頁面為準。")
                        .font(SMKFont.caption()).foregroundStyle(SMKColor.inkMuted)
                    if catalog.products.isEmpty {
                        catalogStatus
                    } else {
                        ForEach(recommended) { product in
                            NavigationLink(value: product) { ProductCard(product: product) }.buttonStyle(.plain)
                        }
                        if !topDrops.isEmpty {
                            Text("降價排行").font(SMKFont.heading(18)).padding(.top, 4)
                            Text("較近 30 天高點降最多").font(SMKFont.caption()).foregroundStyle(SMKColor.inkMuted)
                            ForEach(topDrops) { product in
                                NavigationLink(value: product) { ProductCard(product: product) }.buttonStyle(.plain)
                            }
                        }
                    }
                    if !upcomingEvents.isEmpty {
                        Text("近期檔期").font(SMKFont.heading(18)).padding(.top, 4)
                        ForEach(upcomingEvents) { event in
                            NavigationLink(value: event) {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(event.badge).font(SMKFont.caption()).foregroundStyle(SMKColor.coral)
                                    Text(event.title).font(SMKFont.body(14, weight: .bold)).lineLimit(2)
                                    if !event.dateText.isEmpty {
                                        Text(event.dateText).font(SMKFont.caption()).foregroundStyle(SMKColor.inkMuted)
                                    }
                                }
                                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                                .padding(.horizontal, 12).padding(.vertical, 6)
                                .hardCard(radius: 12)
                            }.buttonStyle(.plain)
                        }
                        Button("看好康日曆", action: showDeals).frame(minHeight: 44)
                            .font(SMKFont.body(14, weight: .semibold))
                    }
                }
                .foregroundStyle(SMKColor.ink)
                .padding(16).padding(.bottom, 24)
            }
            .background(SMKColor.paper.ignoresSafeArea())
            .navigationTitle("首頁")
            .navigationBarTitleDisplayMode(.inline)
            .catalogShortcuts()
            .catalogDestinations()
        }
    }

    @ViewBuilder private var catalogStatus: some View {
        switch catalog.state {
        case .idle, .loading:
            HStack(spacing: 10) {
                ProgressView()
                Text("正在同步最新商品與價格…").font(SMKFont.body(14))
            }.frame(maxWidth: .infinity, alignment: .leading).padding(14).hardCard()
        case .failed(let message):
            VStack(alignment: .leading, spacing: 8) {
                Text(message).font(SMKFont.body(14))
                Button("重試") { Task { await catalog.refresh() } }.frame(minHeight: 44)
            }.frame(maxWidth: .infinity, alignment: .leading).padding(14).hardCard(fill: SMKColor.peach)
        case .ready:
            EmptyView()
        }
    }
}

// MARK: - 液體玻璃分頁列
// iOS 26 起,SwiftUI 的 TabView 自動以 Liquid Glass 呈現(官方:
// 用最新 SDK 編譯,標準元件自動套用新材質)。這裡加上向下滑動時
// 分頁列收起的原生動效;iOS 17–25 走系統預設分頁列,不自製模糊仿造。
// 來源: developer.apple.com/documentation/technologyoverviews/adopting-liquid-glass
//       developer.apple.com/documentation/swiftui/view/tabbarminimizebehavior(_:)
private struct LegacyTabSurface: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content
        } else {
            content.toolbarBackground(SMKColor.paper, for: .tabBar)
                .toolbarBackground(.visible, for: .tabBar)
        }
    }
}

struct LiquidGlassTabBehavior: ViewModifier {
    func body(content: Content) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            content.tabBarMinimizeBehavior(.onScrollDown)
        } else {
            content
        }
        #else
        content
        #endif
    }
}

// MARK: - 逛好康
struct DealsView: View {
    let prefs: UserPreferences
    @EnvironmentObject private var catalog: CatalogStore
    @State private var searchText = ""
    @State private var category: String?
    @State private var sort: Sort = .recommended
    @State private var showFilters = false

    enum Sort: String, CaseIterable, Identifiable {
        case recommended = "預設排序", low = "價格由低到高", high = "價格由高到低"
        var id: String { rawValue }
    }

    @State private var availableCategories: [String] = []

    private func reloadCategories() {
        let counts = catalog.products.reduce(into: [String: Int]()) { $0[$1.category, default: 0] += 1 }
        availableCategories = counts.sorted { $0.value == $1.value ? $0.key < $1.key : $0.value > $1.value }
            .prefix(12).map(\.key)
    }

    private func products(category: String?, sort: Sort) -> [Product] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let filtered = catalog.products.filter { item in
            (category == nil || item.category == category) &&
                (query.isEmpty || item.name.localizedCaseInsensitiveContains(query))
        }
        switch sort {
        case .low: return filtered.sorted { $0.price == $1.price ? $0.id < $1.id : $0.price < $1.price }
        case .high: return filtered.sorted { $0.price == $1.price ? $0.id < $1.id : $0.price > $1.price }
        case .recommended:
            if prefs.catalogPreference == .lowerPrice {
                return filtered.sorted { $0.price == $1.price ? $0.id < $1.id : $0.price < $1.price }
            }
            let kind = HomeRanking.sectionOrder(for: prefs).first ?? .savings
            let ranked = HomeRanking.sort(filtered, in: kind, prefs: prefs)
            let ids = Set(ranked.map(\.id))
            return ranked + filtered.filter { !ids.contains($0.id) }
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("搜尋、挑分類，點商品看價格走勢。").font(SMKFont.body(14))
                    HStack {
                        Image(systemName: "magnifyingglass").foregroundStyle(SMKColor.inkMuted)
                        TextField("搜尋商品或品牌", text: $searchText)
                            .submitLabel(.search).autocorrectionDisabled()
                        if !searchText.isEmpty {
                            Button { searchText = "" } label: { Image(systemName: "xmark.circle.fill").frame(minWidth: 44, minHeight: 44) }
                                .accessibilityLabel("清除搜尋")
                        }
                    }
                    .frame(minHeight: 44).padding(.horizontal, 12).hardCard()
                    Text("商品與價格每小時由本站同步，實際以酷澎頁面為準。")
                        .font(SMKFont.caption(13)).frame(maxWidth: .infinity, alignment: .leading)
                        .padding(10).hardCard(fill: SMKColor.peach, radius: 12)
                    if searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        DealTopicEntries(preferred: prefs.featuredTopic)
                        Text("探索商品").font(SMKFont.heading(21)).padding(.top, 8)
                    }
                    categoryChips
                    HStack { Spacer(minLength: 0); sortControl }
                    let matches = products(category: category, sort: sort)
                    if catalog.products.isEmpty {
                        catalogStatus
                    } else if matches.isEmpty {
                        Text("找不到商品。試試其他關鍵字或切換分類。")
                            .font(SMKFont.body(15, weight: .semibold))
                        RecommendedProductsView()
                    } else if !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Text("\(matches.count) 筆商品").font(SMKFont.caption())
                        ForEach(matches) { item in
                            NavigationLink(value: item) { ProductCard(product: item) }.buttonStyle(.plain)
                        }
                    } else {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 145), spacing: 12)], spacing: 12) {
                            ForEach(matches) { item in
                                NavigationLink(value: item) { ProductTile(product: item) }.buttonStyle(.plain)
                            }
                        }
                    }
                }
                .foregroundStyle(SMKColor.ink)
                .padding(16).padding(.bottom, 32)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(SMKColor.paper.ignoresSafeArea())
            .navigationTitle("逛好康")
            .navigationBarTitleDisplayMode(.inline)
            .catalogShortcuts()
            .catalogDestinations()
            .navigationDestination(for: DealTopic.self) { DealTopicView(topic: $0) }
        }
        .onAppear { reloadCategories() }
        .onChange(of: catalog.products) { _, _ in reloadCategories() }
        // 滑動前先背景載入最前面商品的縮圖
        .task(id: catalog.products.count) {
            ImageCache.shared.prefetch(catalog.products.prefix(36).compactMap(\.imageURL))
        }
        .sheet(isPresented: $showFilters) {
            DealFilters(initialCategory: category, initialSort: sort, categories: availableCategories,
                        count: { products(category: $0, sort: $1).count }) { newCategory, newSort in
                category = newCategory
                sort = newSort
            }
        }
    }

    private var sortControl: some View {
        Button { showFilters = true } label: {
            Label("篩選與排序", systemImage: "slider.horizontal.3").frame(minHeight: 44)
        }.font(SMKFont.body(14, weight: .semibold))
    }

    /// 分類膠囊:橫滑單行、統一高度、長名不換行,排版不會亂。
    private var categoryChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(["全部"] + availableCategories, id: \.self) { name in
                    let value = name == "全部" ? nil : name
                    Button {
                        withAnimation(.smkSpring) { category = value }
                    } label: {
                        Text(name).font(SMKFont.body(14, weight: .semibold)).lineLimit(1)
                            .padding(.horizontal, 14).frame(minHeight: 40)
                            .background(category == value ? SMKColor.yellow : SMKColor.card, in: Capsule())
                            .overlay(Capsule().strokeBorder(SMKColor.ink, lineWidth: 1.5))
                    }.buttonStyle(.plain)
                        .accessibilityAddTraits(category == value ? .isSelected : [])
                }
            }
            .padding(.vertical, 2)
        }
    }
}

struct DealFilters: View {
    @Environment(\.dismiss) private var dismiss
    @State private var category: String?
    @State private var sort: DealsView.Sort
    let categories: [String]
    let count: (String?, DealsView.Sort) -> Int
    let apply: (String?, DealsView.Sort) -> Void

    init(initialCategory: String?, initialSort: DealsView.Sort, categories: [String],
         count: @escaping (String?, DealsView.Sort) -> Int, apply: @escaping (String?, DealsView.Sort) -> Void) {
        _category = State(initialValue: initialCategory)
        _sort = State(initialValue: initialSort)
        self.categories = categories
        self.count = count
        self.apply = apply
    }

    var body: some View {
        NavigationStack {
            Form {
                Picker("分類", selection: $category) {
                    Text("全部").tag(nil as String?)
                    ForEach(categories, id: \.self) { Text($0).tag(Optional($0)) }
                }
                Section("排序") {
                    Picker("排序", selection: $sort) {
                        ForEach(DealsView.Sort.allCases) { Text($0.rawValue).tag($0) }
                    }.pickerStyle(.inline).labelsHidden()
                    Text("排序依本站同步價格，實際以酷澎頁面為準。").font(SMKFont.caption())
                }
                Button("顯示 \(count(category, sort)) 項商品") {
                    apply(category, sort)
                    dismiss()
                }.buttonStyle(HardButtonStyle())
            }
            .scrollContentBackground(.hidden)
            .background(SMKColor.paper)
            .navigationTitle("篩選與排序").navigationBarTitleDisplayMode(.inline)
            .catalogShortcuts()
            .catalogDestinations()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .bottomBar) { Button("重設") { category = nil; sort = .recommended } }
            }
        }
    }
}

struct ProductTile: View {
    let product: Product
    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            ProductImageView(product: product, height: 128, iconSize: 34)
            Text(product.category).font(SMKFont.caption(12)).foregroundStyle(SMKColor.inkMuted)
            Text(product.name).font(SMKFont.body(15, weight: .bold)).lineLimit(3, reservesSpace: true)
            Text("NT$\(product.price.formatted())").font(SMKFont.heading(17))
                .foregroundStyle(SMKColor.coral)
        }
        .foregroundStyle(SMKColor.ink)
        .padding(10).frame(maxWidth: .infinity, alignment: .leading).hardCard()
    }
}

// MARK: - 商品卡片
struct ProductCard: View {
    let product: Product

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            ProductImageView(product: product, height: 92, iconSize: 26)
                .frame(width: 92)

            VStack(alignment: .leading, spacing: 6) {
                Text(product.category).font(SMKFont.caption()).foregroundStyle(SMKColor.inkMuted)

                Text(product.name)
                    .font(SMKFont.body(15, weight: .bold))
                    .foregroundStyle(SMKColor.ink)
                    .lineLimit(2)

                Text("NT$\(product.price.formatted())")
                    .font(SMKFont.heading(19))
                    .foregroundStyle(SMKColor.coral)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .hardCard()
    }

}


/// 商品圖：API 提供酷澎 CDN 圖；關閉圖片或載入中顯示佔位圖示。
struct ProductImageView: View {
    let product: Product
    var height: CGFloat = 72
    var iconSize: CGFloat = 22
    @EnvironmentObject private var catalog: CatalogStore

    var body: some View {
        Group {
            if catalog.showProductImages, let url = product.imageURL {
                CachedProductImage(url: url, iconSize: iconSize)
            } else {
                placeholder
            }
        }
        .frame(maxWidth: .infinity, minHeight: height, maxHeight: height)
        .padding(6)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(SMKColor.ink, lineWidth: 2))
    }

    private var placeholder: some View {
        Image(systemName: "bag")
            .font(.system(size: iconSize))
            .foregroundStyle(SMKColor.inkMuted)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
