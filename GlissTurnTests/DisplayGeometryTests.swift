import CoreGraphics
import XCTest
@testable import GlissTurn

final class DisplayGeometryTests: XCTestCase {
    /// Laptop primary display, 1440×900, Cocoa origin at the bottom-left.
    private let laptop = CGRect(x: 0, y: 0, width: 1440, height: 900)
    private let primaryHeight: CGFloat = 900

    func testQuartzTopOfPrimaryMapsToCocoaTop() {
        let cocoa = DisplayGeometry.cocoaPoint(
            fromQuartz: CGPoint(x: 100, y: 0),
            primaryHeight: primaryHeight
        )
        XCTAssertEqual(cocoa, CGPoint(x: 100, y: 900))
    }

    func testTallerMonitorBottomAlignedKeepsItsUpperBand() {
        // Monitor is 1080 tall and sits to the right, bottoms aligned.
        // Its top 180 pt lie above the laptop, so those Quartz Y values are negative.
        let monitor = CGRect(x: 1440, y: 0, width: 1920, height: 1080)
        let quartz = CGPoint(x: 1600, y: -100) // Cocoa Y = 1000

        XCTAssertEqual(
            DisplayGeometry.screenIndex(
                containingQuartz: quartz,
                primaryHeight: primaryHeight,
                cocoaFrames: [laptop, monitor]
            ),
            1
        )
        // Comparing the raw Quartz point with Cocoa frames misses this band.
        XCTAssertFalse(DisplayGeometry.contains(quartz, in: monitor))
    }

    func testTallerMonitorTopAlignedKeepsItsLowerBand() {
        // Tops aligned: the monitor extends 180 pt below the laptop.
        let monitor = CGRect(x: 1440, y: -180, width: 1920, height: 1080)
        let quartz = CGPoint(x: 1600, y: 1000) // Cocoa Y = -100

        XCTAssertEqual(
            DisplayGeometry.screenIndex(
                containingQuartz: quartz,
                primaryHeight: primaryHeight,
                cocoaFrames: [laptop, monitor]
            ),
            1
        )
        XCTAssertFalse(DisplayGeometry.contains(quartz, in: monitor))
    }

    func testLaptopPointStaysOnTheBuiltInScreen() {
        let monitor = CGRect(x: 1440, y: 0, width: 1920, height: 1080)
        // Cocoa (200, 850) is near the top of the laptop. Quartz Y = 50.
        let quartz = CGPoint(x: 200, y: 50)

        XCTAssertEqual(
            DisplayGeometry.screenIndex(
                containingQuartz: quartz,
                primaryHeight: primaryHeight,
                cocoaFrames: [laptop, monitor]
            ),
            0
        )
    }

    func testPointOutsideEveryScreenMatchesNothing() {
        XCTAssertNil(
            DisplayGeometry.screenIndex(
                containingQuartz: CGPoint(x: -20, y: 40),
                primaryHeight: primaryHeight,
                cocoaFrames: [laptop]
            )
        )
    }
}
