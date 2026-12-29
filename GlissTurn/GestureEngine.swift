import AppKit
import CoreGraphics
import Foundation

/// Captures pointer motion via a CGEvent tap, classifies horizontal flicks,
/// suppresses the drag when a page-turn fires, and asks PreviewKeySender to type.
final class GestureEngine {
    struct Settings {
        var invertDirection = true
        var scopeExternalDisplayOnly = true
        var requirePreviewFrontmost = true
        var useSpaceFallback = false
        var minDistance: CGFloat = 100
        var maxDuration: TimeInterval = 0.35
        var horizontalRatio: CGFloat = 2.0
        var cooldown: TimeInterval = 0.4
    }

    enum Result {
        case next
        case prev
        case ignored(String)
    }

    var settings = Settings()
    var onResult: ((Result) -> Void)?

    private var tap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var gesture: ActiveGesture?
    private var lastFireDate: Date = .distantPast

    /// Movement below this stays a click. Past it, Preview stops seeing the drag.
    static let clickSlop: CGFloat = 6
    /// Marks the mouse-up posted at the press origin so Preview ends a click,
    /// not a selection. The tap must ignore that event.
    private static let syntheticCancelMarker: Int64 = 0x474C5354

    private struct ActiveGesture {
        var start: CGPoint
        var startTime: Date
        var last: CGPoint
        var consuming: Bool
    }

    @discardableResult
    func start() -> Bool {
        stop()

        let mask =
            (1 << CGEventType.leftMouseDown.rawValue)
            | (1 << CGEventType.leftMouseDragged.rawValue)
            | (1 << CGEventType.leftMouseUp.rawValue)

        let callback: CGEventTapCallBack = { proxy, type, event, refcon in
            guard let refcon else { return Unmanaged.passUnretained(event) }
            let engine = Unmanaged<GestureEngine>.fromOpaque(refcon).takeUnretainedValue()
            return engine.handle(proxy: proxy, type: type, event: event)
        }

        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: CGEventMask(mask),
            callback: callback,
            userInfo: UnsafeMutableRawPointer(Unmanaged.passUnretained(self).toOpaque())
        ) else {
            return false
        }

        self.tap = tap
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        runLoopSource = source
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        return true
    }

    func stop() {
        if let source = runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
        }
        if let tap {
            CGEvent.tapEnable(tap: tap, enable: false)
        }
        runLoopSource = nil
        tap = nil
        gesture = nil
    }

    private func handle(proxy: CGEventTapProxy, type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        // Re-enable if macOS disables the tap under load.
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap {
                CGEvent.tapEnable(tap: tap, enable: true)
            }
            return Unmanaged.passUnretained(event)
        }

        let location = event.location
        let now = Date()

        if event.getIntegerValueField(.eventSourceUserData) == Self.syntheticCancelMarker {
            return Unmanaged.passUnretained(event)
        }

        switch type {
        case .leftMouseDown:
            gesture = ActiveGesture(
                start: location,
                startTime: now,
                last: location,
                consuming: false
            )
            return Unmanaged.passUnretained(event)

        case .leftMouseDragged:
            guard var g = gesture else {
                return Unmanaged.passUnretained(event)
            }
            g.last = location
            if FlickClassifier.shouldConsumeDrag(
                start: g.start,
                current: location,
                clickSlop: Self.clickSlop,
                inScope: passesScope(start: g.start),
                previewAllowed: passesFrontmostCheck()
            ) {
                g.consuming = true
            }

            gesture = g
            if g.consuming {
                return nil
            }
            return Unmanaged.passUnretained(event)

        case .leftMouseUp:
            defer { gesture = nil }
            guard let g = gesture else {
                return Unmanaged.passUnretained(event)
            }

            let classification = FlickClassifier.classify(
                start: g.start,
                end: location,
                duration: now.timeIntervalSince(g.startTime),
                settings: settings,
                inScope: passesScope(start: g.start),
                previewAllowed: passesFrontmostCheck()
            )
            switch classification {
            case .fire(let goNext):
                if PageTurnPolicy.isCoolingDown(
                    now: Date(),
                    lastFire: lastFireDate,
                    cooldown: settings.cooldown
                ) {
                    onResult?(.ignored("Cooldown"))
                } else {
                    lastFireDate = Date()
                    let inverted = PageTurnPolicy.resolvedNext(
                        goNext: goNext,
                        invertDirection: settings.invertDirection
                    )
                    PreviewKeySender.sendPageTurn(next: inverted, useSpaceFallback: settings.useSpaceFallback)
                    onResult?(inverted ? .next : .prev)
                }
            case .ignore(let reason):
                if g.consuming {
                    onResult?(.ignored(reason))
                }
            }

            if g.consuming {
                // End Preview's press at the origin so the swallowed drag does
                // not become a selection from the start point to the lift point.
                cancelNativeDrag(at: g.start)
                return nil
            }
            return Unmanaged.passUnretained(event)

        default:
            return Unmanaged.passUnretained(event)
        }
    }

    private func passesFrontmostCheck() -> Bool {
        guard settings.requirePreviewFrontmost else { return true }
        return PreviewKeySender.isPreviewFrontmost()
    }

    private func passesScope(start: CGPoint) -> Bool {
        guard settings.scopeExternalDisplayOnly else { return true }
        return DisplayScope.isOnExternalDisplay(point: start)
    }

    /// Completes the press at the original point after drags were hidden.
    private func cancelNativeDrag(at point: CGPoint) {
        guard let up = CGEvent(
            mouseEventSource: nil,
            mouseType: .leftMouseUp,
            mouseCursorPosition: point,
            mouseButton: .left
        ) else { return }
        up.setIntegerValueField(.eventSourceUserData, value: Self.syntheticCancelMarker)
        up.post(tap: .cghidEventTap)
    }
}

enum DisplayScope {
    static func isOnExternalDisplay(point: CGPoint) -> Bool {
        // `point` is a CGEvent location (Quartz, origin top-left). Screen
        // frames are Cocoa (origin bottom-left), so convert before matching.
        let screens = NSScreen.screens
        guard let primaryHeight = screens.first?.frame.height,
              let index = DisplayGeometry.screenIndex(
                containingQuartz: point,
                primaryHeight: primaryHeight,
                cocoaFrames: screens.map(\.frame)
              ) else {
            return false
        }
        let screen = screens[index]
        if screens.count == 1 {
            // Only one display — allow gestures (clamshell or a single
            // external-as-main setup). Trackpad still shares this screen, so
            // scoping cannot help until a second display appears.
            return true
        }
        return !isBuiltIn(screen)
    }

    static func isBuiltIn(_ screen: NSScreen) -> Bool {
        if DisplayName.isBuiltIn(screen.localizedName) {
            return true
        }
        // Fallback: main screen is often the laptop when lid is open.
        if screen == NSScreen.main, NSScreen.screens.count > 1 {
            let name = screen.localizedName.lowercased()
            return name.contains("macbook") || name.contains("built-in")
        }
        return false
    }
}
