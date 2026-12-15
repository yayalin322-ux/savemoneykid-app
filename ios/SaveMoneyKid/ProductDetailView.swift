import SwiftUI
import UIKit
import CoreTransferable
import UniformTypeIdentifiers

struct ProductDetailView: View {
    let product: Product
    @EnvironmentObject private var store: LocalStore
    @EnvironmentObject private var catalog: CatalogStore
    @Environment(\.openURL) private var openURL
    @State private var showShare = false
    private var quantity: Int { store.quantity(for: product.id) }
    private var share: DealShare { DealShare(product: product) }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 16) {
                if catalog.showProductImages, let imageURL = product.imageURL {
                    AsyncImage(url: imageURL) { phase in
                        switch phase {
                        case .success(let image):
                            image.resizable().scaledToFit()
                        default:
                            Image(systemName: "bag").font(.system(size: 42))
                                .foregroundStyle(SMKColor.inkMuted)
                                .frame(maxWidth: .infinity, minHeight: 128)
                        }
                    }
                    .frame(maxWidth: .infinity).frame(minHeight: 128)
                    .padding(10).hardCard().accessibilityHidden(true)
                }
                Text(product.name).font(SMKFont.heading(20))
                VStack(alignment: .leading, spacing: 6) {
                    Text("每小時同步 · 實際價格以酷澎頁面為準").font(SMKFont.caption(13))
                    Text("NT$\(product.price.formatted())").font(SMKFont.title(30)).foregroundStyle(SMKColor.coral)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14).hardCard()
                if let problem = store.storageProblem {
                    Text(problem).font(SMKFont.caption()).foregroundStyle(SMKColor.coral)
                }
                Button {
                    store.setQuantity(quantity + 1, for: product.id)
                } label: {
                    Label(quantity == LocalData.maxQuantity ? "已達數量上限" : "加入購物車", systemImage: "cart.badge.plus")
                }
                .buttonStyle(HardButtonStyle(isEnabled: quantity < LocalData.maxQuantity))
                .disabled(quantity >= LocalData.maxQuantity)
                if quantity > 0 {
                    Text("購物車內已有 \(quantity) 件").font(SMKFont.caption()).foregroundStyle(SMKColor.inkMuted)
                }
                Button { showShare = true } label: { Label("分享好康", systemImage: "square.and.arrow.up") }
                    .buttonStyle(HardButtonStyle(fill: SMKColor.card))
                if let url = product.affiliateURL {
                    Button { openURL(url) } label: {
                        HStack {
                            Label("購買", systemImage: "bag")
                            Spacer()
                            Text("前往酷澎 · 分潤連結").font(SMKFont.caption(12))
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
                PriceAlertLink(product: product)
                VStack(alignment: .leading, spacing: 10) {
                    Text("近 30 天價格走勢").font(SMKFont.heading(17))
                    PriceChart(values: product.priceHistory)
                        .frame(height: 112).padding(5)
                        .accessibilityLabel("近 30 天價格走勢折線圖")
                    Text("近 30 天最低 NT$\(product.lowestPrice.formatted()) · 最高 NT$\(product.highestPrice.formatted())")
                        .font(SMKFont.caption(13))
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
        .sheet(isPresented: $showShare) {
            DealShareView(deal: share)
        }
    }
}

/// Scroll-driven batches. A future verified catalog can replace this local provider with cursor-based pages.
struct RecommendedProductsView: View {
    let product: Product?
    @State private var visibleCount = 2

    init(product: Product? = nil) { self.product = product }

    @EnvironmentObject private var catalog: CatalogStore

    private var candidates: [Product] {
        guard let product else { return catalog.products }
        let others = catalog.products.filter { $0.id != product.id }
        return others.filter { $0.category == product.category } +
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

struct DealCardFile: Transferable {
    let png: Data
    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .png) { $0.png }
    }
}

@MainActor
private struct DealShareView: View {
    let deal: DealShare
    @Environment(\.dismiss) private var dismiss
    @State private var rendered: UIImage?
    @State private var file: DealCardFile?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    DealShareCard(deal: deal)
                    Text("只分享商品名稱、分類與目前價格，不附購買連結、帳本資料或載具條碼。可用的分享方式由 iOS 顯示。")
                        .font(SMKFont.body(14)).foregroundStyle(SMKColor.inkMuted)
                    if let rendered, let file {
                        ShareLink(item: file, preview: SharePreview("省錢屁孩日記｜好康分享", image: Image(uiImage: rendered))) {
                            Label("分享圖片", systemImage: "square.and.arrow.up")
                        }.buttonStyle(HardButtonStyle())
                    }
                    ShareLink(item: deal.text) {
                        Label("分享文字", systemImage: "text.bubble")
                    }.buttonStyle(HardButtonStyle(fill: SMKColor.card))
                }.padding(16).padding(.bottom, 24)
            }
            .background(SMKColor.paper.ignoresSafeArea())
            .navigationTitle("分享好康").navigationBarTitleDisplayMode(.inline)
            .catalogShortcuts().catalogDestinations()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("關閉") { dismiss() } }
            }
        }
        .onAppear {
            guard file == nil else { return }
            let card = DealShareCard(deal: deal).frame(width: 340).padding(12).background(SMKColor.paper)
            let renderer = ImageRenderer(content: card)
            renderer.scale = 3
            if let image = renderer.uiImage, let png = image.pngData() {
                rendered = image
                file = DealCardFile(png: png)
            }
        }
    }
}

private struct DealShareCard: View {
    let deal: DealShare

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("省錢屁孩日記｜好康分享")
                .font(SMKFont.heading(17))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(13).background(SMKColor.yellow)
            Rectangle().fill(SMKColor.ink).frame(height: 2)
            VStack(alignment: .leading, spacing: 9) {
                Text(deal.name).font(SMKFont.heading(19)).fixedSize(horizontal: false, vertical: true)
                Text(deal.category).font(SMKFont.caption(14))
                Text("目前價格 NT$\(deal.price.formatted())")
                    .font(SMKFont.heading(21)).foregroundStyle(SMKColor.coral)
                Text("價格以酷澎頁面為準，這張圖不含購買連結。")
                    .font(SMKFont.caption(13)).foregroundStyle(SMKColor.inkMuted)
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(14)
        }
        .foregroundStyle(SMKColor.ink)
        .hardCard()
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
