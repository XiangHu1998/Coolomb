import XCTest
@testable import CoolombCore

final class FullChargeOnceTests: XCTestCase {
    private var charge = FullChargeOnce(previousLimit: 80, startedAt: startDate)

    func testEndsWhenUnpluggedFull() {
        XCTAssertFalse(charge.isOver(after: reading(minute: 0, charge: 80, pluggedIn: true)))
        XCTAssertFalse(charge.isOver(after: reading(minute: 60, charge: 100, pluggedIn: true)))
        XCTAssertTrue(charge.isOver(after: reading(minute: 61, charge: 100)))
    }

    func testWaitsForTheChargerWhenStartedOnBattery() {
        XCTAssertFalse(charge.isOver(after: reading(minute: 0, charge: 98)))
        XCTAssertFalse(charge.isOver(after: reading(minute: 30, charge: 70)))
    }

    func testAllowsMovingToAnotherSocket() {
        XCTAssertFalse(charge.isOver(after: reading(minute: 0, charge: 85, pluggedIn: true)))
        XCTAssertFalse(charge.isOver(after: reading(minute: 1, charge: 85)))
        XCTAssertFalse(charge.isOver(after: reading(minute: 5, charge: 85, pluggedIn: true)))
        XCTAssertFalse(charge.isOver(after: reading(minute: 12, charge: 86)))
        XCTAssertTrue(charge.isOver(after: reading(minute: 22, charge: 84)))
    }

    func testEndsAfterTwelveHoursAtTheLatest() {
        XCTAssertFalse(charge.isOver(after: reading(minute: 719, charge: 100, pluggedIn: true)))
        XCTAssertTrue(charge.isOver(after: reading(minute: 720, charge: 100, pluggedIn: true)))
    }
}
