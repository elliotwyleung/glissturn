import XCTest
@testable import GlissTurn

final class PageTurnPolicyTests: XCTestCase {
    func testDefaultMusicBookInvertTurnsRightwardSwipeIntoPrevious() {
        XCTAssertFalse(PageTurnPolicy.resolvedNext(goNext: true, invertDirection: true))
        XCTAssertTrue(PageTurnPolicy.resolvedNext(goNext: false, invertDirection: true))
    }

    func testUninvertedDirectionKeepsRightwardAsNext() {
        XCTAssertTrue(PageTurnPolicy.resolvedNext(goNext: true, invertDirection: false))
        XCTAssertFalse(PageTurnPolicy.resolvedNext(goNext: false, invertDirection: false))
    }

    func testCooldownBlocksASecondTurnInsideTheWindow() {
        let lastFire = Date(timeIntervalSince1970: 1_000)
        XCTAssertTrue(
            PageTurnPolicy.isCoolingDown(
                now: lastFire.addingTimeInterval(0.39),
                lastFire: lastFire,
                cooldown: 0.4
            )
        )
    }

    func testCooldownExpiresAtTheWindow() {
        // 0.5 is exact in binary; 0.4 would round when added to a Date.
        let lastFire = Date(timeIntervalSince1970: 1_000)
        XCTAssertFalse(
            PageTurnPolicy.isCoolingDown(
                now: lastFire.addingTimeInterval(0.5),
                lastFire: lastFire,
                cooldown: 0.5
            )
        )
    }
}
