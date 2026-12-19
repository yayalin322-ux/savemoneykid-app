import SwiftUI
import UserNotifications
import GoogleSignIn

@main
@MainActor
struct SaveMoneyKidApp: App {
    @AppStorage("smk.legalAccepted") private var legalAccepted = false
    @AppStorage("smk.onboardingDone") private var onboardingDone = false
    @AppStorage(AppearanceMode.storageKey) private var appearanceRaw = AppearanceMode.system.rawValue
    @StateObject private var store = LocalStore()
    @StateObject private var catalog = CatalogStore()
    @StateObject private var priceAlerts = PriceAlertStore.shared
    @StateObject private var events = EventStore()
    @StateObject private var router = DeepLinkRouter.shared
    @StateObject private var auth = AuthManager.shared
    @StateObject private var appLock = AppLockController()
    @State private var memberNative = MemberNativeCoordinator.production(auth: AuthManager.shared)
    @State private var showCarrierDuringOnboarding = false
    @State private var agePromptDone = LocalCatalogAge.choice() != nil
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("smk.dropNotifAsked") private var dropNotifAsked = false
    @AppStorage("smk.tourDone") private var tourDone = false
    @AppStorage("smk.loginGateDone") private var loginGateDone = false

    private var preferredScheme: ColorScheme? {
        switch AppearanceMode.resolve(appearanceRaw) {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if appLock.gate.shouldLock {
                    AppLockScreen()
                } else if !legalAccepted {
                    LegalGateView { legalAccepted = true }
                } else if !agePromptDone && !onboardingDone {
                    LocalCatalogAgeView { agePromptDone = true }
                } else if !loginGateDone && auth.profile == nil {
                    LoginGateView { loginGateDone = true }
                } else if onboardingDone {
                    RootView()
                        .fullScreenCover(isPresented: Binding(
                            get: { !tourDone },
                            set: { if !$0 { tourDone = true } }
                        )) {
                            TourView { tourDone = true }
                        }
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
            .background {
                AppSwitchPrivacyCover(enabled: appLock.gate.enabled,
                                      didEnterBackground: { appLock.backgrounded() },
                                      didEnterForeground: { appLock.foregrounded() })
                    .frame(width: 0, height: 0)
            }
            .preferredColorScheme(preferredScheme)
            .environmentObject(router)
            .environmentObject(store)
            .environmentObject(catalog)
            .environmentObject(priceAlerts)
            .environmentObject(events)
            .environmentObject(auth)
            .environment(\.memberScreenAccess, memberNative?.screenAccess)
            .environmentObject(appLock)
            .task {
                if LocalCatalogAge.choice() == nil { priceAlerts.clearPendingProductNotices() }
                await store.loadIfNeeded()
                await catalog.loadIfNeeded()
                await events.loadIfNeeded()
                await auth.restore()
            }
            .onChange(of: auth.identityGeneration) { _, _ in memberNative?.identityDidChange() }
            .onChange(of: store.readState) { _, _ in
                if scenePhase == .active { updateLedgerReminder() }
            }
            .onChange(of: scenePhase) { _, phase in
                if phase == .background { appLock.backgrounded() }
                guard phase == .active else { return }
                appLock.foregrounded()
                ActivityLog.recordOpen()
                // 降價自動通知預設開,第一次回到前景時請求一次權限
                if !dropNotifAsked, UserPreferences.load().priceDropNotifications != false {
                    dropNotifAsked = true
                    UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
                }
                // 提醒時間跟著她的活躍時段走
                updateLedgerReminder()
            }
            .onOpenURL { url in
                if GIDSignIn.sharedInstance.handle(url) { return }
                router.handle(url)
            }
        }
    }
    private func updateLedgerReminder() {
        guard store.readState.allowsWrites, UserPreferences.load().ledgerReminder == true else { return }
        LedgerReminder.setEnabled(true, hour: NotificationTiming.activeHour(expenses: store.data.expenses))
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

struct LocalCatalogAgeView: View {
    @EnvironmentObject private var catalog: CatalogStore
    @EnvironmentObject private var events: EventStore
    @EnvironmentObject private var priceAlerts: PriceAlertStore
    @State private var choosing = false
    @State private var date = Date()
    @State private var error: String?
    let onDone: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("先確認一下年齡").font(SMKFont.body(26, weight: .bold))
                Text("生日只用來判斷這支手機是否顯示限齡商品，不會儲存生日或上傳。略過也能正常記帳和逛一般好康。")
                    .font(SMKFont.body(15))
                if choosing {
                    DatePicker("出生日期", selection: $date, in: (LocalCatalogAge.calendar.date(byAdding: .year, value: -120, to: Date()) ?? .distantPast)...Date(), displayedComponents: .date)
                        .environment(\.calendar, LocalCatalogAge.calendar)
                        .environment(\.timeZone, LocalCatalogAge.calendar.timeZone)
                    Button("確認") { save(date) }.buttonStyle(HardButtonStyle(fill: SMKColor.card))
                } else {
                    Button("選擇出生日期") { choosing = true }.buttonStyle(HardButtonStyle(fill: SMKColor.card))
                }
                Button("先略過（隱藏限齡商品）") { save(nil) }.buttonStyle(HardButtonStyle(fill: SMKColor.card))
                if let error { Text(error).font(SMKFont.caption()) }
            }
            .padding(20)
        }
        .foregroundStyle(SMKColor.ink)
        .background(SMKColor.paper.ignoresSafeArea())
    }
    private func save(_ date: Date?) {
        do {
            let allowed = try LocalCatalogAge.save(date)
            catalog.setAgeVisibility(allowed)
            events.setAgeVisibility(allowed)
            if !allowed { priceAlerts.clearPendingProductNotices() }
            onDone()
        } catch {
            catalog.setAgeVisibility(false)
            events.setAgeVisibility(false)
            priceAlerts.clearPendingProductNotices()
            error = "無法儲存年齡設定，已先隱藏限齡商品。"
            if date == nil && LocalCatalogAge.choice() != true { onDone() }
        }
    }
}
