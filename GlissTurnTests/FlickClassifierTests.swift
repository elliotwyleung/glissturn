import CoreGraphics
import XCTest
@testable import GlissTurn

final class FlickClassifierTests: XCTestCase {
    private let origin = CGPoint(x: 400, y: 300)
    private var settings = GestureEngine.Settings()

    override func setUp() {
        super.setUp()
        settings = GestureEngine.Settings()
        settings.invertDirection = false
    }

    func testRightwardFlickFiresNext() {
        let result = classify(dx: 120, dy: 8, duration: 0.2)
        XCTAssertEqual(result, .fire(next: true))
    }

    func testLeftwardFlickFiresPrevious() {
        let result = classify(dx: -140, dy: -10, duration: 0.18)
        XCTAssertEqual(result, .fire(next: false))
    }

    func testExactMinimumDistanceFires() {
        let result = classify(dx: 100, dy: 0, duration: 0.2)
        XCTAssertEqual(result, .fire(next: true))
    }

    func testShortNudgeIsIgnored() {
        let result = classify(dx: 40, dy: 2, duration: 0.12)
        XCTAssertEqual(result, .ignore("Too short"))
    }

    func testVerticalDragIsIgnored() {
        let result = classify(dx: 120, dy: 80, duration: 0.2)
        XCTAssertEqual(result, .ignore("Not horizontal enough"))
    }

    func testExactHorizontalRatioIsIgnored() {
        // absX <= absY * ratio; 100 <= 50 * 2, so the boundary stays ignored.
        let result = classify(dx: 100, dy: 50, duration: 0.2)
        XCTAssertEqual(result, .ignore("Not horizontal enough"))
    }

    func testSlowDragIsIgnored() {
        let result = classify(dx: 160, dy: 4, duration: 0.36)
        XCTAssertEqual(result, .ignore("Too slow"))
    }

    func testExactMaximumDurationFires() {
        let result = classify(dx: 160, dy: 4, duration: 0.35)
        XCTAssertEqual(result, .fire(next: true))
    }

    func testOutOfScopeFlickIsIgnored() {
        let result = FlickClassifier.classify(
            start: origin,
            end: CGPoint(x: origin.x + 140, y: origin.y),
            duration: 0.2,
            settings: settings,
            inScope: false,
            previewAllowed: true
        )
        XCTAssertEqual(result, .ignore("Outside scoped display"))
    }

    func testPreviewNotFrontmostIsIgnored() {
        let result = FlickClassifier.classify(
            start: origin,
            end: CGPoint(x: origin.x + 140, y: origin.y),
            duration: 0.2,
            settings: settings,
            inScope: true,
            previewAllowed: false
        )
        XCTAssertEqual(result, .ignore("Preview not frontmost"))
    }

    func testScopeIsCheckedBeforeDistance() {
        let result = FlickClassifier.classify(
            start: origin,
            end: CGPoint(x: origin.x + 10, y: origin.y),
            duration: 0.1,
            settings: settings,
            inScope: false,
            previewAllowed: true
        )
        XCTAssertEqual(result, .ignore("Outside scoped display"))
    }

    func testDragIsConsumedAfterClickSlopOnScopedScore() {
        XCTAssertFalse(
            FlickClassifier.shouldConsumeDrag(
                start: origin,
                current: CGPoint(x: origin.x + 3, y: origin.y),
                clickSlop: GestureEngine.clickSlop,
                inScope: true,
                previewAllowed: true
            )
        )
        XCTAssertTrue(
            FlickClassifier.shouldConsumeDrag(
                start: origin,
                current: CGPoint(x: origin.x + 8, y: origin.y),
                clickSlop: GestureEngine.clickSlop,
                inScope: true,
                previewAllowed: true
            )
        )
    }

    func testDragIsNotConsumedOutsideScopeOrWhenPreviewIsBackground() {
        let moved = CGPoint(x: origin.x + 20, y: origin.y)
        XCTAssertFalse(
            FlickClassifier.shouldConsumeDrag(
                start: origin,
                current: moved,
                clickSlop: GestureEngine.clickSlop,
                inScope: false,
                previewAllowed: true
            )
        )
        XCTAssertFalse(
            FlickClassifier.shouldConsumeDrag(
                start: origin,
                current: moved,
                clickSlop: GestureEngine.clickSlop,
                inScope: true,
                previewAllowed: false
            )
        )
    }

    private func classify(dx: CGFloat, dy: CGFloat, duration: TimeInterval) -> FlickClassifier.Result {
        FlickClassifier.classify(
            start: origin,
            end: CGPoint(x: origin.x + dx, y: origin.y + dy),
            duration: duration,
            settings: settings,
            inScope: true,
            previewAllowed: true
        )
    }
}
