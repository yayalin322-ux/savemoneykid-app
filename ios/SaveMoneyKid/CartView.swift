import SwiftUI

struct CartView: View {
    @EnvironmentObject private var store: LocalStore
    @EnvironmentObject private var catalog: CatalogStore
    private var rows: [CartRow] { store.data.cartRows(in: catalog.products) }
    private var subtotal: Int { rows.reduce(0) { $0 + $1.subtotal } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Label("存在這支手機，不會同步到酷澎。價格每小時同步，實際以酷澎頁面為準。", systemImage: "info.circle")
                    .font(SMKFont.body(14)).frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14).hardCard(fill: SMKColor.peach)
                if let problem = store.storageProblem {
                    Text(problem).font(SMKFont.caption()).foregroundStyle(SMKColor.coral)
                }
                if store.readState == .loading {
                    ProgressView("正在讀取購物車")
                } else if store.readState == .unreadable {
                    EmptyView() // Already reported above; unreadable data is not an empty cart.
                } else if rows.isEmpty {
                    ContentUnavailableView("購物車還是空的", systemImage: "cart", description: Text("在商品詳情點「加入購物車」。"))
                } else {
                    Text("左滑商品可以移除。").font(SMKFont.caption()).foregroundStyle(SMKColor.inkMuted)
                    ForEach(rows) { row in
                        SwipeToRemove(remove: { _ = store.setQuantity(0, for: row.id) }) {
                            cartRow(row)
                        }
                        .accessibilityAction(named: "從購物車移除") {
                            withAnimation(.smkSpring) { _ = store.setQuantity(0, for: row.id) }
                        }
                    }
                    VStack(alignment: .leading, spacing: 5) {
                        Text("小計").font(SMKFont.heading(16))
                        Text("NT$\(subtotal.formatted())").font(SMKFont.title(28)).foregroundStyle(SMKColor.coral)
                        Text("按同步價格與數量估算，不是可結帳總金額。購買請到商品頁點「購買」前往酷澎。").font(SMKFont.caption())
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14).hardCard()
                }
                VStack(alignment: .leading, spacing: 6) {
                    Label("降價通知", systemImage: "bell")
                        .font(SMKFont.heading(16))
                    Text("購物車和逛過的商品，價格比上次看到的低就自動發本機通知，不用設定。可在「設定」關閉。")
                        .font(SMKFont.body(13)).foregroundStyle(SMKColor.inkMuted)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14).hardCard()
            }
            .foregroundStyle(SMKColor.ink)
            .padding(16).padding(.bottom, 28)
        }
        .background(SMKColor.paper.ignoresSafeArea())
        .navigationTitle("購物車")
        .navigationBarTitleDisplayMode(.inline)
        .catalogShortcuts(current: .cart)
    }

    /// 單列商品:圖片＋名稱＋單價＋數量,整列可點進詳情。
    private func cartRow(_ row: CartRow) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 12) {
                ProductImageView(product: row.product, height: 76, iconSize: 24)
                    .frame(width: 76)
                VStack(alignment: .leading, spacing: 6) {
                    NavigationLink(value: row.product) {
                        HStack(alignment: .top) {
                            Text(row.product.name)
                                .font(SMKFont.body(15, weight: .bold))
                                .lineLimit(2)
                            Spacer(minLength: 4)
                            Image(systemName: "chevron.right")
                                .font(.system(size: 12)).padding(.top, 3)
                        }
                        .frame(minHeight: 44).contentShape(Rectangle())
                    }.buttonStyle(.plain)
                    Text("單件 NT$\(row.product.price.formatted())")
                        .font(SMKFont.body(14, weight: .semibold)).foregroundStyle(SMKColor.coral)
                    Stepper(value: Binding(
                        get: { store.quantity(for: row.id) },
                        set: { _ = store.setQuantity($0, for: row.id) }
                    ), in: 1...LocalData.maxQuantity) {
                        Text("數量：\(row.quantity)")
                    }
                }
            }
        }
        .padding(14).hardCard()
    }
}
