import AppKit
import CoreGraphics
import Foundation

enum PreviewKeySender {
    static let previewBundleID = "com.apple.Preview"

    static func isPreviewFrontmost() -> Bool {
        NSWorkspace.shared.frontmostApplication?.bundleIdentifier == previewBundleID
    }

    /// Sends a page-turn keystroke.
    /// - Parameters:
    ///   - next: true → next page, false → previous
    ///   - useSpaceFallback: if true, use Space / Shift-Space instead of ← / →
    static func sendPageTurn(next: Bool, useSpaceFallback: Bool) {
        if useSpaceFallback {
            postKey(keyCode: 49 /* space */, flags: next ? [] : .maskShift)
        } else {
            // kVK_LeftArrow = 123, kVK_RightArrow = 124
            postKey(keyCode: next ? 124 : 123, flags: [])
        }
    }

    private static func postKey(keyCode: CGKeyCode, flags: CGEventFlags) {
        guard let source = CGEventSource(stateID: .hidSystemState) else { return }

        guard let down = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: true),
              let up = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: false)
        else { return }

        down.flags = flags
        up.flags = flags
        down.post(tap: .cghidEventTap)
        up.post(tap: .cghidEventTap)
    }
}
