import SwiftUI
import LocalAuthentication
import UIKit

@MainActor
final class AppLockController: ObservableObject {
    private static let key = "smk.faceIDAppLock.v1"
    @Published private(set) var gate: AppLockState
    @Published private(set) var message: String?
    private let defaults: UserDefaults
    private var prompt: LAContext?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        gate = AppLockState(enabled: defaults.bool(forKey: Self.key))
    }

    func backgrounded() {
        gate.lockForBackground()
        prompt?.invalidate()
        prompt = nil
        message = nil
    }

    func unlock() async {
        guard gate.shouldLock else { return }
        await authenticate(reason: "解鎖省錢屁孩日記")
    }

    func changeSetting(to enabled: Bool) async {
        guard enabled != gate.enabled, !gate.shouldLock, gate.attempt == nil else { return }
        if enabled {
            let biometrics = LAContext()
            var error: NSError?
            guard biometrics.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error),
                  biometrics.biometryType == .faceID else {
                message = "請先在 iPhone 設定啟用 Face ID 並確認可用，再來開啟。"
                return
            }
        }
        await authenticate(reason: enabled ? "開啟 App 的 Face ID 鎖定" : "關閉 App 的 Face ID 鎖定",
                           setting: enabled)
    }

    private func authenticate(reason: String, setting: Bool? = nil) async {
        guard let attempt = gate.beginAttempt() else { return }
        message = nil
        let context = LAContext()
        prompt = context
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            _ = gate.finish(attempt, authenticated: false)
            prompt = nil
            message = "無法驗證裝置擁有者。請先確認 iPhone 有設定裝置密碼。"
            return
        }
        do {
            let ok = try await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)
            guard gate.attempt == attempt else { return }
            prompt = nil
            if gate.finish(attempt, authenticated: ok, setEnabled: setting), let setting {
                defaults.set(setting, forKey: Self.key)
            } else if !ok {
                message = "沒有完成驗證，請再試一次。"
            }
        } catch {
            guard gate.attempt == attempt else { return }
            prompt = nil
            _ = gate.finish(attempt, authenticated: false)
            switch (error as? LAError)?.code {
            case .userCancel, .appCancel, .systemCancel: break
            default: message = "驗證沒有成功，請重試 Face ID 或使用裝置密碼。"
            }
        }
    }
}

struct AppLockScreen: View {
    @EnvironmentObject private var lock: AppLockController

    var body: some View {
        VStack(spacing: 18) {
            Spacer(minLength: 14)
            VStack(spacing: 12) {
                Image(systemName: "faceid").font(SMKFont.title(34)).foregroundStyle(SMKColor.onYellow)
                    .frame(width: 66, height: 66).background(SMKColor.yellow, in: Circle())
                    .overlay(Circle().strokeBorder(SMKColor.ink, lineWidth: 1.5))
                    .accessibilityHidden(true)
                Text("省錢屁孩日記已鎖定").font(SMKFont.title(23))
                Text("用 Face ID 或 iPhone 裝置密碼解鎖。")
                    .font(SMKFont.body(14)).foregroundStyle(SMKColor.inkMuted)
                if let message = lock.message {
                    Text(message).font(SMKFont.caption(13)).foregroundStyle(SMKColor.coral)
                }
                Button { Task { await lock.unlock() } } label: {
                    Label(lock.gate.attempt == nil ? "解鎖 App" : "驗證中…", systemImage: "lock.open")
                }
                .buttonStyle(HardButtonStyle(isEnabled: lock.gate.attempt == nil, enabledInk: SMKColor.onYellow))
                .disabled(lock.gate.attempt != nil)
            }
            .multilineTextAlignment(.center)
            .padding(18).hardCard()
            Spacer(minLength: 14)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(16)
        .foregroundStyle(SMKColor.ink)
        .background(SMKColor.paper.ignoresSafeArea())
    }
}

/// Cover the entire host window, not only the SwiftUI root behind a presented sheet.
/// This is a preview mask, not OS-level screenshot prevention or encryption.
struct AppSwitchPrivacyCover: UIViewRepresentable {
    var enabled: Bool
    var didEnterBackground: @MainActor () -> Void

    func makeUIView(context: Context) -> PrivacyAnchor { PrivacyAnchor() }
    func updateUIView(_ anchor: PrivacyAnchor, context: Context) {
        anchor.didEnterBackground = didEnterBackground
        anchor.setEnabled(enabled)
    }
    static func dismantleUIView(_ anchor: PrivacyAnchor, coordinator: ()) { anchor.removeCover() }

    @MainActor
    final class PrivacyAnchor: UIView {
        private var enabled = false
        private weak var cover: UIView?
        var didEnterBackground: (@MainActor () -> Void)?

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
            // Let the SwiftUI foreground update paint the lock screen before uncovering.
            DispatchQueue.main.async { [weak self, weak scene] in
                guard scene?.activationState == .foregroundActive else { return }
                self?.removeCover()
            }
        }

        func removeCover() { cover?.removeFromSuperview(); cover = nil }
    }
}
