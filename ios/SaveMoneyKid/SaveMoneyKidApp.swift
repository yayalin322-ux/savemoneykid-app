import SwiftUI

@main
@MainActor
struct SaveMoneyKidApp: App {
    @AppStorage("smk.legalAccepted") private var legalAccepted = false
    @AppStorage("smk.onboardingDone") private var onboardingDone = false
    @StateObject private var store = LocalStore()
    @StateObject private var catalog = CatalogStore()
    @StateObject private var priceAlerts = PriceAlertStore.shared
    @StateObject private var events = EventStore()
    @StateObject private var router = DeepLinkRouter.shared
    @State private var showCarrierDuringOnboarding = false
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            Group {
                if !legalAccepted {
                    LegalGateView { legalAccepted = true }
                } else if onboardingDone {
                    RootView()
                } else {
                    NavigationStack {
                        OnboardingView { onboardingDone = true }
                            .navigationTitle("開始使用").navigationBarTitleDisplayMode(.inline)
                            .catalogShortcuts().catalogDestinations()
                    }
                    .onChange(of: router.pendingDestination, initial: true) { _, destination in
                        if destination == .carrier {
                            showCarrierDuringOnboarding = true
                            router.consume()
                        }
                    }
                    .sheet(isPresented: $showCarrierDuringOnboarding) {
                        NavigationStack {
                            CarrierView()
                                .navigationTitle("手機載具").navigationBarTitleDisplayMode(.inline)
                                .catalogShortcuts().catalogDestinations()
                                .toolbar {
                                    ToolbarItem(placement: .cancellationAction) {
                                        Button("完成") { showCarrierDuringOnboarding = false }
                                    }
                                }
                        }
                    }
                }
            }
            .environmentObject(router)
            .environmentObject(store)
            .environmentObject(catalog)
            .environmentObject(priceAlerts)
            .environmentObject(events)
            .task {
                await catalog.loadIfNeeded()
                await events.loadIfNeeded()
            }
            .onChange(of: scenePhase) { _, phase in
                guard phase == .active else { return }
                ActivityLog.recordOpen()
                // 提醒時間跟著她的活躍時段走
                if UserPreferences.load().ledgerReminder == true {
                    LedgerReminder.setEnabled(true, hour: NotificationTiming.activeHour(expenses: store.data.expenses))
                }
            }
            .onOpenURL { url in
                router.handle(url)
            }
        }
    }
}

/// 深連結路由:
///   savemoneykid://carrier  → 打開 App 並直接開啟「手機載具」(小工具用)
///   savemoneykid://deal/<id> → 預留給正式商品,原型不處理
final class DeepLinkRouter: ObservableObject {
    static let shared = DeepLinkRouter()

    enum Destination: Equatable {
        case carrier
    }

    @Published var pendingDestination: Destination? = nil

    func handle(_ url: URL) {
        guard url.scheme == "savemoneykid" else { return }
        if url.host == "carrier" {
            pendingDestination = .carrier
        }
    }

    func consume() {
        pendingDestination = nil
    }
}
