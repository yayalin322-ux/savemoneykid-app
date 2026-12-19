import SwiftUI
import Foundation

enum CatalogRoute: Hashable { case search, cart }

private struct CatalogDestinations: ViewModifier {
    @EnvironmentObject private var catalog: CatalogStore
    @EnvironmentObject private var events: EventStore
    func body(content: Content) -> some View {
        content
            .navigationDestination(for: Product.self) { requested in
                if let product = catalog.product(id: requested.id) { ProductDetailView(product: product) }
                else { ContentUnavailableView("目前無法顯示這項商品", systemImage: "bag") }
            }
            .navigationDestination(for: SiteEvent.self) { requested in
                if let event = events.events.first(where: { $0.id == requested.id }) { SiteEventDetailView(event: event) }
                else { ContentUnavailableView("目前無法顯示這項好康", systemImage: "calendar") }
            }
            .navigationDestination(for: CatalogRoute.self) { route in
                switch route {
                case .search: CatalogSearchView()
                case .cart: CartView()
                }
            }
    }
}

private struct CatalogShortcuts: ViewModifier {
    var current: CatalogRoute?
    var focusSearch: (() -> Void)?

    func body(content: Content) -> some View {
        content.toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                if current == .search, let focusSearch {
                    Button(action: focusSearch) { Label("搜尋", systemImage: "magnifyingglass") }
                } else {
                    NavigationLink(value: CatalogRoute.search) { Label("搜尋", systemImage: "magnifyingglass") }
                }
                if current == .cart {
                    Image(systemName: "cart.fill").accessibilityLabel("目前在購物車")
                } else {
                    NavigationLink(value: CatalogRoute.cart) { Label("購物車", systemImage: "cart") }
                }
            }
        }
    }
}

extension View {
    func catalogDestinations() -> some View { modifier(CatalogDestinations()) }
    func catalogShortcuts(current: CatalogRoute? = nil, focusSearch: (() -> Void)? = nil) -> some View {
        modifier(CatalogShortcuts(current: current, focusSearch: focusSearch))
    }
}

private struct CatalogSearchView: View {
    @EnvironmentObject private var catalog: CatalogStore
    @State private var query = ""
    @FocusState private var editing: Bool
    @AppStorage("smk.searchHistory.v1") private var historyData = Data()
    @State private var didFocus = false
    private let suggestions = ["保溫", "居家生活", "粉餅", "服飾"]
    private var recent: [String] {
        let all = (try? JSONDecoder().decode([String].self, from: historyData)) ?? []
        return catalog.allowsRestricted ? all : all.filter { !LocalCatalogAge.restricted($0) }
    }
    private var term: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var matches: [Product] {
        guard !term.isEmpty else { return [] }
        return catalog.products.filter {
            $0.name.localizedCaseInsensitiveContains(term) || $0.category.localizedCaseInsensitiveContains(term)
        }
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 14) {
                HStack {
                    Image(systemName: "magnifyingglass").accessibilityHidden(true)
                    TextField("搜尋商品、品牌或分類", text: $query)
                        .focused($editing).submitLabel(.search).autocorrectionDisabled()
                        .onSubmit { submit(query) }
                    if !query.isEmpty {
                        Button { query = ""; editing = true } label: {
                            Image(systemName: "xmark.circle.fill").frame(width: 44, height: 44)
                        }.accessibilityLabel("清除搜尋")
                    }
                }.frame(minHeight: 44).padding(.horizontal, 12).hardCard()
                    .piggyFieldPerch(visible: query.isEmpty)
                Text("搜尋已同步的商品與價格，每小時更新。")
                    .font(SMKFont.caption()).foregroundStyle(SMKColor.inkMuted)
                if term.isEmpty {
                    searchSuggestions
                    RecommendedProductsView()
                } else if matches.isEmpty {
                    Text("找不到符合「\(term)」的商品。")
                        .font(SMKFont.body(15, weight: .semibold))
                    RecommendedProductsView()
                } else {
                    Text("\(matches.count) 筆商品").font(SMKFont.caption())
                    ForEach(matches) { product in
                        NavigationLink(value: product) { ProductCard(product: product) }.buttonStyle(.plain)
                    }
                }
            }
            .foregroundStyle(SMKColor.ink)
            .padding(16).padding(.bottom, 24)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(SMKColor.paper.ignoresSafeArea())
        .navigationTitle("搜尋商品").navigationBarTitleDisplayMode(.inline)
        .catalogShortcuts(current: .search, focusSearch: { editing = true })
        .task {
            guard !didFocus else { return }
            editing = true
            didFocus = true
        }
    }

    private var searchSuggestions: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("最近搜尋").font(SMKFont.heading(18))
                Spacer()
                if !recent.isEmpty {
                    Button("清除") { historyData = Data() }.frame(minHeight: 44)
                        .accessibilityLabel("清除最近搜尋")
                }
            }
            if recent.isEmpty {
                Text("還沒有搜尋紀錄。").font(SMKFont.caption(13)).foregroundStyle(SMKColor.inkMuted)
            } else {
                VStack(spacing: 0) {
                    ForEach(recent, id: \.self) { keyword in
                        Button { submit(keyword) } label: {
                            HStack {
                                Text(keyword).lineLimit(1)
                                Spacer()
                                Image(systemName: "arrow.up.right").accessibilityHidden(true)
                            }.frame(minHeight: 44).contentShape(Rectangle())
                        }.buttonStyle(.plain)
                    }
                }.padding(.horizontal, 12).hardCard()
            }
            Text("推薦關鍵字").font(SMKFont.heading(18)).padding(.top, 4)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 78), spacing: 8)], spacing: 8) {
                ForEach(suggestions, id: \.self) { keyword in
                    Button { submit(keyword) } label: {
                        Text(keyword).font(SMKFont.body(14, weight: .semibold))
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(SMKColor.card, in: Capsule())
                            .overlay(Capsule().strokeBorder(SMKColor.ink, lineWidth: 1.5))
                    }.buttonStyle(.plain)
                }
            }
        }
    }

    private func submit(_ keyword: String) {
        let cleaned = String(keyword.trimmingCharacters(in: .whitespacesAndNewlines).prefix(80))
        guard !cleaned.isEmpty else { return }
        query = cleaned
        editing = false
        let updated = [cleaned] + recent.filter { $0.caseInsensitiveCompare(cleaned) != .orderedSame }
        if let encoded = try? JSONEncoder().encode(Array(updated.prefix(6))) { historyData = encoded }
    }

}
