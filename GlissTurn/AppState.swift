import AppKit
import Combine
import Foundation
import SwiftUI

@MainActor
final class AppState: ObservableObject {
    enum LastResult: String {
        case next
        case prev
        case ignored
        case none
    }

    @Published var isArmed = false {
        didSet { UserDefaults.standard.set(isArmed, forKey: Keys.armed); syncEngine() }
    }

    @Published var invertDirection = true {
        didSet { UserDefaults.standard.set(invertDirection, forKey: Keys.invert); applySettings() }
    }

    @Published var scopeExternalDisplayOnly = true {
        didSet { UserDefaults.standard.set(scopeExternalDisplayOnly, forKey: Keys.scopeExternal); applySettings() }
    }

    @Published var requirePreviewFrontmost = true {
        didSet { UserDefaults.standard.set(requirePreviewFrontmost, forKey: Keys.requirePreview); applySettings() }
    }

    @Published var useSpaceFallback = false {
        didSet { UserDefaults.standard.set(useSpaceFallback, forKey: Keys.spaceFallback); applySettings() }
    }

    @Published private(set) var accessibilityTrusted = false
    @Published private(set) var lastResult: LastResult = .none
    @Published private(set) var lastResultDetail = "—"
    @Published private(set) var tapInstalled = false

    private let gestureEngine = GestureEngine()
    private var accessibilityPoll: AnyCancellable?
    private var settingsCloseObserver: NSObjectProtocol?
    private var settingsWindow: NSWindow?

    private enum Keys {
        static let armed = "glissturn.armed"
        static let invert = "glissturn.invert"
        static let scopeExternal = "glissturn.scopeExternal"
        static let requirePreview = "glissturn.requirePreview"
        static let spaceFallback = "glissturn.spaceFallback"
    }

    init() {
        gestureEngine.onResult = { [weak self] result in
            Task { @MainActor in
                self?.handle(result)
            }
        }

        invertDirection = UserDefaults.standard.object(forKey: Keys.invert) as? Bool ?? true
        scopeExternalDisplayOnly = UserDefaults.standard.object(forKey: Keys.scopeExternal) as? Bool ?? true
        requirePreviewFrontmost = UserDefaults.standard.object(forKey: Keys.requirePreview) as? Bool ?? true
        useSpaceFallback = UserDefaults.standard.bool(forKey: Keys.spaceFallback)
        applySettings()

        refreshAccessibilityStatus()

        // Restore arm last so the event tap starts only after settings + callback are ready.
        if UserDefaults.standard.bool(forKey: Keys.armed) {
            isArmed = true
        }

        accessibilityPoll = Timer.publish(every: 2.0, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                self?.refreshAccessibilityStatus()
            }
    }

    func refreshAccessibilityStatus() {
        let trusted = AccessibilityPermission.isTrusted(prompt: false)
        accessibilityTrusted = trusted
        if trusted, isArmed, !tapInstalled {
            syncEngine()
        }
        if !trusted {
            tapInstalled = false
        }
    }

    /// Opens Mac Privacy → Accessibility only.
    /// Do not also show the AX trust dialog here — that stacks a second popup
    /// on top of Settings (and the password sheet when flipping the toggle).
    func requestAccessibility() {
        AccessibilityPermission.openSystemSettings()
        refreshAccessibilityStatus()
    }

    func openAccessibilitySettings() {
        AccessibilityPermission.openSystemSettings()
    }

    /// Opens this app's Settings window.
    /// macOS 14+ rejects `showSettingsWindow:` for a SwiftUI Settings scene and
    /// shows "Please use SettingsLink…". Menu-bar extras also need a real
    /// window we own, plus a brief `.regular` activation, so Settings comes
    /// forward for an `LSUIElement` agent.
    func openAppSettings() {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate()

        let window = settingsWindow ?? makeSettingsWindow()
        settingsWindow = window
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()

        if let existing = settingsCloseObserver {
            NotificationCenter.default.removeObserver(existing)
        }
        settingsCloseObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.willCloseNotification,
            object: window,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                NSApp.setActivationPolicy(.accessory)
                if let observer = self.settingsCloseObserver {
                    NotificationCenter.default.removeObserver(observer)
                    self.settingsCloseObserver = nil
                }
            }
        }
    }

    private func makeSettingsWindow() -> NSWindow {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 420, height: 360),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        window.title = "GlissTurn Settings"
        window.isReleasedWhenClosed = false
        window.center()
        window.contentView = NSHostingView(
            rootView: SettingsView()
                .environmentObject(self)
                .frame(width: 420, height: 360)
        )
        return window
    }

    func arm() {
        refreshAccessibilityStatus()
        guard accessibilityTrusted else {
            requestAccessibility()
            isArmed = false
            return
        }
        isArmed = true
    }

    func disarm() {
        isArmed = false
    }

    func toggleArmed() {
        if isArmed {
            disarm()
        } else {
            arm()
        }
    }

    private func syncEngine() {
        if isArmed, accessibilityTrusted {
            tapInstalled = gestureEngine.start()
            if !tapInstalled {
                lastResult = .ignored
                lastResultDetail = "Event tap failed — check Accessibility"
                isArmed = false
            }
        } else {
            gestureEngine.stop()
            tapInstalled = false
        }
    }

    private func applySettings() {
        gestureEngine.settings = GestureEngine.Settings(
            invertDirection: invertDirection,
            scopeExternalDisplayOnly: scopeExternalDisplayOnly,
            requirePreviewFrontmost: requirePreviewFrontmost,
            useSpaceFallback: useSpaceFallback,
            minDistance: 100,
            maxDuration: 0.35,
            horizontalRatio: 2.0,
            cooldown: 0.4
        )
    }

    private func handle(_ result: GestureEngine.Result) {
        switch result {
        case .next:
            lastResult = .next
            lastResultDetail = "Next page"
        case .prev:
            lastResult = .prev
            lastResultDetail = "Previous page"
        case .ignored(let reason):
            lastResult = .ignored
            lastResultDetail = reason
        }
    }
}
