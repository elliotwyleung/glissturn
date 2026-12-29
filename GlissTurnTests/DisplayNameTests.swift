import XCTest
@testable import GlissTurn

final class DisplayNameTests: XCTestCase {
    func testLaptopPanelNamesAreBuiltIn() {
        XCTAssertTrue(DisplayName.isBuiltIn("Built-in Retina Display"))
        XCTAssertTrue(DisplayName.isBuiltIn("Color LCD"))
        XCTAssertTrue(DisplayName.isBuiltIn("Liquid Retina XDR"))
    }

    func testExternalMonitorNamesAreNotBuiltIn() {
        XCTAssertFalse(DisplayName.isBuiltIn("DELL P2418HT"))
        XCTAssertFalse(DisplayName.isBuiltIn("Touch Monitor"))
        XCTAssertFalse(DisplayName.isBuiltIn("LG UltraFine"))
    }
}
