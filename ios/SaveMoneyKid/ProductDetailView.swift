import SwiftUI
import UIKit

struct ProductDetailView: View {
    let product: Product
    @EnvironmentObject private var store: LocalStore
    @EnvironmentObject private var catalog: CatalogStore
    @EnvironmentObject private var priceAlerts: PriceAlertStore
    @Environment(\.openURL) private var openURL
    @State private var flying = false
    @State private var flyEnd = false
    private var quantity: Int { store.quantity(for: product.id) }

    /// 加入購物車:商品縮小飛進右上角的購物車圖示。
    private func flyToCart() {
        guard !flying else { return }
        flying = true
        flyEnd = false
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) { flying = false }
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 16) {
                if catalog.showProductImages, let imageURL = product.imageURL {
                    CachedProductImage(url: imageURL, iconSize: 42, maxPixel: 400)
                        .scaledToFit()
                        .frame(maxWidth: .infinity).frame(minHeight: 128, maxHeight: 220)
                        .padding(10).hardCard().accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: 10) {
                    Text(product.name).font(SMKFont.heading(20))
                    Text("每小時同步 · 實際價格以酷澎頁面為準").font(SMKFont.caption(13)).foregroundStyle(SMKColor.inkMuted)
                    Text("NT$\(product.price.formatted())").font(SMKFont.title(30)).foregroundStyle(SMKColor.coral)
                    HStack(spacing: 12) {
                        Label("近 30 天最低 NT$\(product.lowestPrice.formatted())", systemImage: "arrow.down.to.line")
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Label("最高 NT$\(product.highestPrice.formatted())", systemImage: "arrow.up.to.line")
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .font(SMKFont.caption(13)).foregroundStyle(SMKColor.inkMuted)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14).hardCard()
                if let problem = store.storageProblem {
                    Text(problem).font(SMKFont.caption()).foregroundStyle(SMKColor.coral)
                }
                Button {
                    store.setQuantity(quantity + 1, for: product.id)
                    flyToCart()
                } label: {
                    Label(quantity == LocalData.maxQuantity ? "已達數量上限" : "加入購物車", systemImage: "cart.badge.plus")
                }
                .buttonStyle(HardButtonStyle(isEnabled: quantity < LocalData.maxQuantity))
                .disabled(quantity >= LocalData.maxQuantity)
                if quantity > 0 {
                    Text("購物車內已有 \(quantity) 件").font(SMKFont.caption()).foregroundStyle(SMKColor.inkMuted)
                }
                Button {
                    priceAlerts.toggleWatch(product.id)
                    UISelectionFeedbackGenerator().selectionChanged()
                } label: {
                    Label(priceAlerts.isWatching(product.id) ? "價格變動會通知你" : "價格變動提醒",
                          systemImage: priceAlerts.isWatching(product.id) ? "bell.fill" : "bell")
                }
                .buttonStyle(HardButtonStyle(fill: priceAlerts.isWatching(product.id) ? SMKColor.yellow : SMKColor.card))
                .accessibilityHint("開關這個商品的價格變動通知")
                Text("開啟後，這個商品價格有變動就發本機通知，不用設目標價。")
                    .font(SMKFont.caption()).foregroundStyle(SMKColor.inkMuted)
                if let url = product.pageURL ?? product.affiliateURL {
                    ShareLink(item: url) {
                        Label("分享好康", systemImage: "square.and.arrow.up")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(HardButtonStyle(fill: SMKColor.card))
                }
                if let url = product.affiliateURL {
                    Button { openURL(url) } label: {
                        HStack {
                            Label("前往購買", systemImage: "bag")
                        }.padding(.horizontal, 12)
                    }
                    .buttonStyle(HardButtonStyle())
                } else {
                    Button {} label: {
                        HStack {
                            Label("購買", systemImage: "bag")
                            Spacer()
                            Text("連結尚未啟用").font(SMKFont.caption(12))
                        }.padding(.horizontal, 12)
                    }
                    .buttonStyle(HardButtonStyle(isEnabled: false)).disabled(true)
                }
                VStack(alignment: .leading, spacing: 10) {
                    Text("近 30 天價格走勢").font(SMKFont.heading(17))
                    PriceChart(values: product.priceHistory)
                        .frame(height: 112).padding(5)
                        .accessibilityLabel("近 30 天價格走勢折線圖")
                    if let checked = product.lastPriceCheckedAt {
                        Text("上次查價：\(checked.formatted(date: .abbreviated, time: .shortened))")
                            .font(SMKFont.caption()).foregroundStyle(SMKColor.inkMuted)
                    }
                }
                .padding(14).hardCard()
                RecommendedProductsView(product: product)
            }
            .foregroundStyle(SMKColor.ink)
            .padding(16).padding(.bottom, 32)
        }
        .background(SMKColor.paper.ignoresSafeArea())
        .navigationTitle("商品詳情").navigationBarTitleDisplayMode(.inline)
        .catalogShortcuts()
        .onAppear { ProductViewLog.record(product.id) }
        .overlay {
            if flying {
                GeometryReader { geo in
                    Group {
                        if let url = product.imageURL {
                            CachedProductImage(url: url, iconSize: 26, maxPixel: 200)
                        } else {
                            Image(systemName: "bag.fill").font(.system(size: 26))
                                .foregroundStyle(SMKColor.inkMuted)
                        }
                    }
                    .frame(width: 76, height: 76)
                    .background(Color.white, in: Circle())
                    .overlay(Circle().stroke(SMKColor.ink, lineWidth: 2))
                    .scaleEffect(flyEnd ? 0.22 : 1)
                    .opacity(flyEnd ? 0.15 : 1)
                    .position(x: flyEnd ? geo.size.width - 52 : geo.size.width / 2,
                              y: flyEnd ? 20 : geo.size.height * 0.45)
                    .onAppear {
                        // 延一個 runloop 再起跑:不然「圓點出現」跟「飛到終點」會併進同一次更新,
                        // 圓點一出來就在終點(又小又淡),實機上看起來就像沒有動畫。
                        DispatchQueue.main.async {
                            withAnimation(.easeIn(duration: 0.55)) { flyEnd = true }
                        }
                    }
                }
                .allowsHitTesting(false)
            }
        }
    }
}

/// Scroll-driven batches. A future verified catalog can replace this local provider with cursor-based pages.
struct RecommendedProductsView: View {
    let product: Product?
    @State private var visibleCount = 2

    init(product: Product? = nil) { self.product = product }

    @EnvironmentObject private var catalog: CatalogStore
    @State private var candidates: [Product] = []

    private func reloadCandidates() {
        guard let product else { candidates = catalog.products; return }
        let others = catalog.products.filter { $0.id != product.id }
        candidates = others.filter { $0.category == product.category } +
            others.filter { $0.category != product.category }
    }

    var body: some View {
        LazyVStack(alignment: .leading, spacing: 12) {
            Text(product == nil ? "推薦商品" : "你可能也會喜歡").font(SMKFont.heading(21))
            Text("往下滑接著逛，價格每小時更新。")
                .font(SMKFont.caption(13)).foregroundStyle(SMKColor.inkMuted)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 145), spacing: 12)], spacing: 12) {
                ForEach(Array(candidates.prefix(visibleCount))) { item in
                    NavigationLink(value: item) { ProductTile(product: item) }.buttonStyle(.plain)
                }
            }
            EmptyView()
                .onAppear { reloadCandidates() }
                .onChange(of: catalog.products) { _, _ in reloadCandidates() }
            if visibleCount < candidates.count {
                // A separate identity ensures each new end-of-page sentinel can trigger.
                Button("載入更多推薦") { loadMore(after: visibleCount) }
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .id(visibleCount)
                    .task(id: visibleCount) { [currentCount = visibleCount] in
                        do { try await Task.sleep(for: .milliseconds(150)) } catch { return }
                        loadMore(after: currentCount)
                    }
            } else {
                Text("已看完這批推薦。")
                    .font(SMKFont.caption()).foregroundStyle(SMKColor.inkMuted)
            }
        }
    }

    private func loadMore(after previousCount: Int) {
        guard previousCount == visibleCount else { return }
        visibleCount = min(previousCount + 2, candidates.count)
    }
}

// MARK: - 簡易價格走勢圖
struct PriceChart: View {
    let values: [Int]

    var body: some View {
        GeometryReader { geo in
            let minV = Double(values.min() ?? 0)
            let maxV = Double(values.max() ?? 1)
            let range = max(maxV - minV, 1)
            let stepX = geo.size.width / CGFloat(max(values.count - 1, 1))

            ZStack {
                // 均價參考線
                Path { path in
                    let avg = Double(values.reduce(0, +)) / Double(max(values.count, 1))
                    let y = geo.size.height * (1 - CGFloat((avg - minV) / range))
                    path.move(to: CGPoint(x: 0, y: y))
                    path.addLine(to: CGPoint(x: geo.size.width, y: y))
                }
                .stroke(SMKColor.inkMuted, style: StrokeStyle(lineWidth: 1, dash: [4, 4]))

                // 走勢線
                Path { path in
                    for (i, v) in values.enumerated() {
                        let x = stepX * CGFloat(i)
                        let y = geo.size.height * (1 - CGFloat((Double(v) - minV) / range))
                        if i == 0 { path.move(to: CGPoint(x: x, y: y)) }
                        else { path.addLine(to: CGPoint(x: x, y: y)) }
                    }
                }
                .stroke(SMKColor.coral, lineWidth: 2.5)

                // 端點
                ForEach(Array(values.enumerated()), id: \.offset) { i, v in
                    let x = stepX * CGFloat(i)
                    let y = geo.size.height * (1 - CGFloat((Double(v) - minV) / range))
                    Circle()
                        .fill(SMKColor.yellow)
                        .overlay(Circle().stroke(SMKColor.ink, lineWidth: 1.5))
                        .frame(width: 8, height: 8)
                        .position(x: x, y: y)
                }
            }
        }
    }
}
