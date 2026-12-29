import CoreGraphics
import Foundation

/// Pure flick rules used by the event tap. Kept free of AppKit so unit tests
/// can cover distance, direction, speed, scope, and Preview-frontmost checks.
enum FlickClassifier {
    enum Result: Equatable {
        case fire(next: Bool)
        case ignore(String)
    }

    static func classify(
        start: CGPoint,
        end: CGPoint,
        duration: TimeInterval,
        settings: GestureEngine.Settings,
        inScope: Bool,
        previewAllowed: Bool
    ) -> Result {
        if !inScope {
            return .ignore("Outside scoped display")
        }
        if !previewAllowed {
            return .ignore("Preview not frontmost")
        }

        let dx = end.x - start.x
        let dy = end.y - start.y
        let absX = abs(dx)
        let absY = abs(dy)

        if absX < settings.minDistance {
            return .ignore("Too short")
        }
        if absX <= absY * settings.horizontalRatio {
            return .ignore("Not horizontal enough")
        }
        if duration > settings.maxDuration {
            return .ignore("Too slow")
        }

        // Positive Δx (rightward) → next page before invert is applied.
        return .fire(next: dx > 0)
    }

    /// Once a press on the score moves past click slop, hide the rest of the
    /// drag from Preview so the flick cannot paint a text selection.
    static func shouldConsumeDrag(
        start: CGPoint,
        current: CGPoint,
        clickSlop: CGFloat,
        inScope: Bool,
        previewAllowed: Bool
    ) -> Bool {
        let dx = current.x - start.x
        let dy = current.y - start.y
        return hypot(dx, dy) >= clickSlop && inScope && previewAllowed
    }
}

enum PageTurnPolicy {
    static func resolvedNext(goNext: Bool, invertDirection: Bool) -> Bool {
        invertDirection ? !goNext : goNext
    }

    static func isCoolingDown(now: Date, lastFire: Date, cooldown: TimeInterval) -> Bool {
        now.timeIntervalSince(lastFire) < cooldown
    }
}

enum DisplayGeometry {
    /// `CGEvent.location` uses Quartz coordinates: origin at the top-left of
    /// the primary display, Y growing downward. `NSScreen.frame` uses Cocoa
    /// coordinates: origin at the bottom-left of the primary display, Y
    /// growing upward. X is the same in both spaces.
    static func cocoaPoint(fromQuartz point: CGPoint, primaryHeight: CGFloat) -> CGPoint {
        CGPoint(x: point.x, y: primaryHeight - point.y)
    }

    /// Half-open hit test matching `NSMouseInRect`: the minimum edges count
    /// as inside, the maximum edges belong to the next screen.
    static func contains(_ point: CGPoint, in frame: CGRect) -> Bool {
        point.x >= frame.minX && point.x < frame.maxX
            && point.y >= frame.minY && point.y < frame.maxY
    }

    static func screenIndex(
        containingQuartz point: CGPoint,
        primaryHeight: CGFloat,
        cocoaFrames: [CGRect]
    ) -> Int? {
        let cocoa = cocoaPoint(fromQuartz: point, primaryHeight: primaryHeight)
        return cocoaFrames.firstIndex { contains(cocoa, in: $0) }
    }
}

enum DisplayName {
    /// Built-in / laptop screens typically report `localizedName` containing
    /// "Built-in", "Color LCD", or "Liquid Retina".
    static func isBuiltIn(_ localizedName: String) -> Bool {
        let name = localizedName.lowercased()
        return name.contains("built-in")
            || name.contains("color lcd")
            || name.contains("liquid retina")
    }
}
