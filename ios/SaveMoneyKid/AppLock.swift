import SwiftUI
import LocalAuthentication
import UIKit

@MainActor
final class AppLockController: ObservableObject {
    private static let faceKey = "smk.faceIDAppLock.v1"
    private static let passcodeKey = "smk.localAppPasscode.enabled.v1"
    @Published private(set) var gate: AppLockState
    @Published private(set) var faceEnabled: Bool
    @Published private(set) var passcodeEnabled: Bool
    @Published private(set) var message: String?
    private let defaults: UserDefaults
    private let clock = ContinuousClock()
    private var prompt: LAContext?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let face = defaults.bool(forKey: Self.faceKey), pin = defaults.bool(forKey: Self.passcodeKey)
        faceEnabled = face
        passcodeEnabled = pin
        gate = AppLockState(enabled: face || pin)
    }

    func backgrounded() {
        gate.enterBackground(at: clock.now)
        prompt?.invalidate()
        prompt = nil
        message = nil
    }

    func foregrounded() { gate.enterForeground(at: clock.now) }

    func clearMessage() { message = nil }

    func unlock(useDeviceRecovery: Bool = false) async {
        guard gate.shouldLock else { return }
        let useFaceOnly = faceEnabled && passcodeEnabled && !useDeviceRecovery
        await authorize(reason: "解鎖省錢屁孩日記", policy: useFaceOnly ? .deviceOwnerAuthenticationWithBiometrics : .deviceOwnerAuthentication) { _ in true }
    }

    func unlock(passcode: String) async {
        guard gate.shouldLock, passcodeEnabled, gate.attempt == nil, AppPasscodePolicy.valid(passcode) else { return }
        guard let attempt = gate.beginAttempt() else { return }
        message = nil
        do {
            guard var record = try AppPasscodeStorage.read() else { throw AppPasscodeStorage.StorageError.unavailable }
            let seconds = record.attempts.remaining(now: .now)
            if seconds > 0 {
                _ = gate.finish(attempt, authenticated: false)
                message = "請等 \(seconds) 秒再試 App 密碼。"
                return
            }
            let saved = record
            let matched = try await Task.detached(priority: .userInitiated) { try AppPasscodeStorage.matches(passcode, saved) }.value
            guard gate.attempt == attempt else { return }
            if matched {
                if record.attempts.failures > 0 {
                    record.attempts = .init()
                    try AppPasscodeStorage.write(record)
                }
                _ = gate.finish(attempt, authenticated: true)
            } else {
                record.attempts.recordFailure(now: .now)
                try AppPasscodeStorage.write(record)
                _ = gate.finish(attempt, authenticated: false)
                let wait = record.attempts.remaining(now: .now)
                message = wait == 0 ? "App 密碼不正確。" : "試錯太多次，請等 \(wait) 秒或用裝置驗證。"
            }
        } catch {
            guard gate.attempt == attempt else { return }
            _ = gate.finish(attempt, authenticated: false)
            message = "讀取 App 密碼設定失敗。請用裝置驗證解鎖後重新設定。"
        }
    }

    func changeFaceSetting(to enabled: Bool) async {
        guard enabled != faceEnabled, !gate.shouldLock, gate.attempt == nil else { return }
        if enabled {
            let biometrics = LAContext()
            var error: NSError?
            guard biometrics.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error),
                  biometrics.biometryType == .faceID else {
                message = "請先在 iPhone 設定啟用 Face ID 並確認可用，再來開啟。"
                return
            }
        }
        await authorize(reason: enabled ? "開啟 App 的 Face ID 鎖定" : "關閉 App 的 Face ID 鎖定") { _ in
            defaults.set(enabled, forKey: Self.faceKey)
            faceEnabled = enabled
            return enabled || passcodeEnabled
        }
    }

    func setPasscode(_ passcode: String, confirmation: String) async -> Bool {
        guard !gate.shouldLock, gate.attempt == nil, passcode == confirmation,
              AppPasscodePolicy.eligibleForSetup(passcode) else { return false }
        return await authorize(reason: passcodeEnabled ? "更改 App 密碼" : "設定 App 密碼") { attempt in
            let record = try await Task.detached(priority: .userInitiated) { try AppPasscodeStorage.makeRecord(passcode) }.value
            guard gate.attempt == attempt, !gate.shouldLock else { throw CancellationError() }
            try AppPasscodeStorage.write(record)
            defaults.set(true, forKey: Self.passcodeKey)
            passcodeEnabled = true
            return true
        }
    }

    func disablePasscode() async {
        guard passcodeEnabled, !gate.shouldLock, gate.attempt == nil else { return }
        await authorize(reason: "關閉 App 密碼") { _ in
            try AppPasscodeStorage.delete()
            defaults.set(false, forKey: Self.passcodeKey)
            passcodeEnabled = false
            return faceEnabled
        }
    }

    @discardableResult
    private func authorize(reason: String, policy: LAPolicy = .deviceOwnerAuthentication,
                           apply: (UUID) async throws -> Bool) async -> Bool {
        guard let attempt = gate.beginAttempt() else { return false }
        message = nil
        let context = LAContext()
        prompt = context
        var error: NSError?
        guard context.canEvaluatePolicy(policy, error: &error) else {
            _ = gate.finish(attempt, authenticated: false)
            prompt = nil
            message = policy == .deviceOwnerAuthenticationWithBiometrics
                ? "Face ID 目前不可用，可以改用 App 密碼。"
                : "無法驗證裝置擁有者，請確認 iPhone 有設裝置密碼。"
            return false
        }
        do {
            let ok = try await context.evaluatePolicy(policy, localizedReason: reason)
            guard gate.attempt == attempt else { return false }
            prompt = nil
            guard ok else {
                _ = gate.finish(attempt, authenticated: false)
                message = "沒有完成驗證，請再試一次。"
                return false
            }
            let enabled = try await apply(attempt)
            return gate.finish(attempt, authenticated: true, setEnabled: enabled)
        } catch {
            guard gate.attempt == attempt else { return false }
            prompt = nil
            _ = gate.finish(attempt, authenticated: false)
            switch (error as? LAError)?.code {
            case .userCancel, .appCancel, .systemCancel: break
            default: message = "沒有完成驗證或儲存。請重試，或使用其他解鎖方式。"
            }
            return false
        }
    }
}

struct AppLockScreen: View {
    @EnvironmentObject private var lock: AppLockController
    @State private var showPasscode = false

    var body: some View {
        VStack(spacing: 18) {
            Spacer(minLength: 14)
            VStack(spacing: 12) {
                Image(systemName: lock.faceEnabled ? "faceid" : "lock.fill")
                    .font(SMKFont.title(34)).foregroundStyle(SMKColor.onYellow)
                    .frame(width: 66, height: 66).background(SMKColor.yellow, in: Circle())
                    .overlay(Circle().strokeBorder(SMKColor.ink, lineWidth: 1.5))
                    .accessibilityHidden(true)
                Text("省錢屁孩日記已鎖定").font(SMKFont.title(23))
                Text(lock.passcodeEnabled ? "可以用自訂的 App 密碼解鎖。" : "用 Face ID 或 iPhone 裝置密碼解鎖。")
                    .font(SMKFont.body(14)).foregroundStyle(SMKColor.inkMuted)
                if let message = lock.message {
                    Text(message).font(SMKFont.caption(13)).foregroundStyle(SMKColor.coral)
                }
                if lock.faceEnabled {
                    Button { Task { await lock.unlock() } } label: {
                        Label(lock.gate.attempt == nil ? "使用 Face ID" : "驗證中…", systemImage: "faceid")
                    }
                    .buttonStyle(HardButtonStyle(isEnabled: lock.gate.attempt == nil, enabledInk: SMKColor.onYellow))
                }
                if lock.passcodeEnabled {
                    Button { lock.clearMessage(); showPasscode = true } label: { Label("使用 App 密碼", systemImage: "number") }
                        .buttonStyle(HardButtonStyle(fill: lock.faceEnabled ? SMKColor.peach : SMKColor.yellow,
                                                    isEnabled: lock.gate.attempt == nil,
                                                    enabledInk: lock.faceEnabled ? nil : SMKColor.onYellow))
                    Button("忘了 App 密碼？用裝置驗證") { Task { await lock.unlock(useDeviceRecovery: true) } }
                        .font(SMKFont.caption(13)).foregroundStyle(SMKColor.coral)
                        .frame(minHeight: 44)
                }
            }
            .disabled(lock.gate.attempt != nil)
            .multilineTextAlignment(.center)
            .padding(18).hardCard()
            Spacer(minLength: 14)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(16)
        .foregroundStyle(SMKColor.ink)
        .background(SMKColor.paper.ignoresSafeArea())
        .sheet(isPresented: $showPasscode) {
            AppPasscodeEntry(purpose: .unlock).environmentObject(lock)
        }
    }
}

struct AppPasscodeEntry: View {
    enum Purpose { case unlock, setup }
    let purpose: Purpose
    @EnvironmentObject private var lock: AppLockController
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @State private var pin = ""
    @State private var confirmation = ""
    @FocusState private var focused: Bool

    private var setup: Bool { purpose == .setup }
    private var ready: Bool {
        lock.gate.attempt == nil && (setup ? AppPasscodePolicy.eligibleForSetup(pin) && confirmation == pin : AppPasscodePolicy.valid(pin))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 12) {
                        Label(setup ? "設定 App 密碼" : "輸入 App 密碼", systemImage: "lock")
                            .font(SMKFont.heading())
                        Text(setup ? "使用 6 位數字。不要用六個相同數字或連號。更改設定前先驗證這支 iPhone。" : "請輸入你設定的 6 位數 App 密碼。")
                            .font(SMKFont.caption(13)).foregroundStyle(SMKColor.inkMuted)
                        SecureField("6 位數 App 密碼", text: $pin).keyboardType(.numberPad).focused($focused)
                            .padding(10).background(SMKColor.muted, in: RoundedRectangle(cornerRadius: 10))
                        if setup {
                            SecureField("再輸入一次", text: $confirmation).keyboardType(.numberPad)
                                .padding(10).background(SMKColor.muted, in: RoundedRectangle(cornerRadius: 10))
                            if !confirmation.isEmpty, confirmation != pin { warning("兩次的 App 密碼不同。") }
                            if AppPasscodePolicy.valid(pin), !AppPasscodePolicy.eligibleForSetup(pin) { warning("請改用較不容易猜的 6 位數字。") }
                        }
                        if let message = lock.message { warning(message) }
                    }
                    .padding(16).hardCard()
                    Button(setup ? "驗證並儲存" : "解鎖 App") { submit() }
                        .buttonStyle(HardButtonStyle(isEnabled: ready, enabledInk: SMKColor.onYellow)).disabled(!ready)
                }
                .font(SMKFont.body()).foregroundStyle(SMKColor.ink).padding(16)
            }
            .background(SMKColor.paper.ignoresSafeArea())
            .navigationTitle(setup ? "App 密碼" : "解鎖 App").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() }.disabled(lock.gate.attempt != nil) } }
            .interactiveDismissDisabled(lock.gate.attempt != nil)
            .onAppear { lock.clearMessage(); focused = true }
            .onChange(of: scenePhase) { _, phase in
                if phase == .background { pin = ""; confirmation = ""; dismiss() }
            }
        }
    }

    private func warning(_ text: String) -> some View {
        Text(text).font(SMKFont.caption(13)).foregroundStyle(SMKColor.coral)
    }

    private func submit() {
        guard ready else { return }
        let value = pin, repeated = confirmation
        pin = ""; confirmation = ""; focused = false
        Task {
            if setup {
                if await lock.setPasscode(value, confirmation: repeated) { dismiss() }
            } else {
                await lock.unlock(passcode: value)
                if !lock.gate.shouldLock { dismiss() }
            }
        }
    }
}

/// Cover the entire host window, not only the SwiftUI root behind a presented sheet.
/// This is a preview mask, not OS-level screenshot prevention or encryption.
struct AppSwitchPrivacyCover: UIViewRepresentable {
    var enabled: Bool
    var didEnterBackground: @MainActor () -> Void
    var didEnterForeground: @MainActor () -> Void

    func makeUIView(context: Context) -> PrivacyAnchor { PrivacyAnchor() }
    func updateUIView(_ anchor: PrivacyAnchor, context: Context) {
        anchor.didEnterBackground = didEnterBackground
        anchor.didEnterForeground = didEnterForeground
        anchor.setEnabled(enabled)
    }
    static func dismantleUIView(_ anchor: PrivacyAnchor, coordinator: ()) { anchor.removeCover() }

    @MainActor
    final class PrivacyAnchor: UIView {
        private var enabled = false
        private weak var cover: UIView?
        var didEnterBackground: (@MainActor () -> Void)?
        var didEnterForeground: (@MainActor () -> Void)?

        override init(frame: CGRect) {
            super.init(frame: frame)
            isUserInteractionEnabled = false
            isAccessibilityElement = false
            NotificationCenter.default.addObserver(self, selector: #selector(willDeactivate(_:)), name: UIScene.willDeactivateNotification, object: nil)
            NotificationCenter.default.addObserver(self, selector: #selector(didActivate(_:)), name: UIScene.didActivateNotification, object: nil)
            NotificationCenter.default.addObserver(self, selector: #selector(didBackground(_:)), name: UIScene.didEnterBackgroundNotification, object: nil)
        }

        required init?(coder: NSCoder) { fatalError("Storyboard initialization is unsupported") }

        func setEnabled(_ value: Bool) {
            enabled = value
            if !value { removeCover() }
        }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            if window == nil { removeCover() }
        }

        @objc private func willDeactivate(_ notification: Notification) {
            guard enabled, let window, let scene = notification.object as? UIWindowScene,
                  scene === window.windowScene else { return }
            removeCover()
            let mask = UIView(frame: window.bounds)
            mask.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            mask.backgroundColor = UIColor.adaptive(light: 0xFFFAF0, dark: 0x241C16)
            mask.isUserInteractionEnabled = false
            mask.accessibilityElementsHidden = true
            window.addSubview(mask)
            cover = mask
        }

        @objc private func didBackground(_ notification: Notification) {
            guard let scene = notification.object as? UIWindowScene, scene === window?.windowScene else { return }
            didEnterBackground?()
        }

        @objc private func didActivate(_ notification: Notification) {
            guard let scene = notification.object as? UIWindowScene, scene === window?.windowScene else { return }
            didEnterForeground?()
            // Let the SwiftUI foreground update paint the lock screen before uncovering.
            DispatchQueue.main.async { [weak self, weak scene] in
                guard scene?.activationState == .foregroundActive else { return }
                self?.removeCover()
            }
        }

        func removeCover() { cover?.removeFromSuperview(); cover = nil }
    }
}
