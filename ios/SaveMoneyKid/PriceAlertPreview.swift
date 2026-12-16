import SwiftUI

struct PriceAlertRoute: Hashable { let product: Product }

struct PriceAlertLink: View {
    let product: Product
    @EnvironmentObject private var alerts: PriceAlertStore

    var body: some View {
        NavigationLink(value: PriceAlertRoute(product: product)) {
            HStack {
                Label("到價提醒", systemImage: "bell")
                Spacer()
                if let target = alerts.target(for: product.id) {
                    Text("目標 NT$\(target.formatted())").font(SMKFont.caption(13))
                }
                Image(systemName: "chevron.right").accessibilityHidden(true)
            }
            .frame(minHeight: 44).padding(.horizontal, 12)
            .foregroundStyle(SMKColor.coral).hardCard(fill: SMKColor.peach, radius: 12)
        }.buttonStyle(.plain)
    }
}

struct PriceAlertPreview: View {
    let product: Product
    @EnvironmentObject private var alerts: PriceAlertStore
    @State private var targetInput = ""
    @State private var saved = false
    @State private var watchDrop = false

    private var historyLow: Int? { product.priceHistory.filter { $0 > 0 }.min() }
    private var suggestion: Int? { historyLow.map { max(1, Int((Double($0) * 0.95).rounded())) } }
    private var entered: Int? { Expense.validAmount(targetInput) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                card("商品") {
                    Text(product.name).font(SMKFont.body(15, weight: .bold))
                    Text("目前價格 NT$\(product.price.formatted())").foregroundStyle(SMKColor.coral)
                }
                card("目標價格") {
                    Text("價格降到設定金額或更低時，發手機本機通知。")
                    HStack {
                        Text("NT$")
                        TextField("輸入目標價格", text: $targetInput)
                            .keyboardType(.numberPad)
                            .textFieldStyle(.roundedBorder)
                            .accessibilityLabel("輸入目標價格，新台幣")
                            .onChange(of: targetInput) { _, _ in saved = false }
                    }
                    AmountDialRow(amount: $targetInput)
                    Text("按住位數滑到數字放開；超過 9999 直接打字。")
                        .font(SMKFont.caption()).foregroundStyle(SMKColor.inkMuted)
                    if !targetInput.isEmpty && entered == nil {
                        Text("請輸入大於零的整數。").font(SMKFont.caption()).foregroundStyle(SMKColor.coral)
                    }
                    if let historyLow, let suggestion {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("建議 NT$\(suggestion.formatted())").fontWeight(.bold)
                                Text("近 30 天最低 NT$\(historyLow.formatted())，再低約 5%。")
                                    .font(SMKFont.caption()).foregroundStyle(SMKColor.inkMuted)
                            }
                            Spacer()
                            Button("帶入") { targetInput = String(suggestion) }
                                .frame(minHeight: 44).accessibilityLabel("帶入建議價格")
                        }
                    }
                }
                card("降價通知") {
                    Toggle("有降價就通知我", isOn: $watchDrop)
                        .font(SMKFont.body(15, weight: .bold))
                        .tint(SMKColor.coral)
                        .onChange(of: watchDrop) { _, on in
                            alerts.setWatchDrop(productID: product.id, on: on)
                        }
                    Text("不用設目標價；每次同步只要比上次看到的價格低，就發本機通知。一樣是 App 開啟同步時檢查。")
                        .font(SMKFont.caption(13)).foregroundStyle(SMKColor.inkMuted)
                }
                card("通知方式") {
                    Label("手機本機通知", systemImage: "bell")
                    Text("第一次儲存時會請你允許通知權限。App 每小時同步價格，同步時檢查是否到價；不使用簡訊或電子郵件。若 App 長時間沒有開啟，檢查會延後到下次開啟時進行。")
                        .font(SMKFont.caption(13)).foregroundStyle(SMKColor.inkMuted)
                }
                Button(saved ? "已儲存" : "儲存提醒", action: save)
                    .buttonStyle(HardButtonStyle(isEnabled: entered != nil && !saved))
                    .disabled(entered == nil || saved)
                if alerts.target(for: product.id) != nil {
                    Button("移除此提醒", role: .destructive) {
                        alerts.remove(productID: product.id)
                        targetInput = ""
                        saved = false
                    }.frame(minHeight: 44)
                }
            }
            .foregroundStyle(SMKColor.ink).padding(16).padding(.bottom, 24)
        }
        .background(SMKColor.paper.ignoresSafeArea())
        .navigationTitle("到價提醒").navigationBarTitleDisplayMode(.inline)
        .catalogShortcuts()
        .onAppear {
            watchDrop = alerts.watchingDrop(for: product.id)
            if let existing = alerts.target(for: product.id) { targetInput = String(existing) }
        }
    }

    private func save() {
        guard let entered else { return }
        alerts.set(productID: product.id, target: entered)
        saved = true
    }

    private func card<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(SMKFont.heading(17))
            content().font(SMKFont.body(14))
        }.frame(maxWidth: .infinity, alignment: .leading).padding(14).hardCard()
    }
}
