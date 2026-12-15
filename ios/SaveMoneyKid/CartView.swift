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
                if rows.isEmpty {
                    ContentUnavailableView("購物車還是空的", systemImage: "cart", description: Text("在商品詳情點「加入購物車」。"))
                } else {
                    ForEach(rows) { row in
                        VStack(alignment: .leading, spacing: 8) {
                            NavigationLink(value: row.product) {
                                HStack {
                                    Text(row.product.name).font(SMKFont.body(15, weight: .bold))
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                }.frame(minHeight: 44).contentShape(Rectangle())
                            }.buttonStyle(.plain)
                            Text("單件 NT$\(row.product.price.formatted())")
                                .font(SMKFont.body(14, weight: .semibold)).foregroundStyle(SMKColor.coral)
                            PriceAlertLink(product: row.product)
                            Stepper(value: Binding(
                                get: { store.quantity(for: row.id) },
                                set: { store.setQuantity($0, for: row.id) }
                            ), in: 1...LocalData.maxQuantity) {
                                Text("數量：\(row.quantity)")
                            }
                            Button(role: .destructive) {
                                store.setQuantity(0, for: row.id)
                            } label: {
                                Label("從購物車移除", systemImage: "trash").frame(minHeight: 44)
                            }.buttonStyle(.plain).foregroundStyle(SMKColor.coral)
                        }
                        .padding(14).hardCard()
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
                    Label("到價提醒", systemImage: "bell")
                        .font(SMKFont.heading(16))
                    Text("點商品列的「到價提醒」設定目標價。價格降到目標或更低時，發手機本機通知。")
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
}
