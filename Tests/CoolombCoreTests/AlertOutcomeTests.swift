import XCTest
@testable import CoolombCore

final class AlertOutcomeTests: XCTestCase {
    private func isResolved(_ kind: BatteryAlert.Kind, by reading: BatteryReading) -> Bool {
        kind.isResolved(by: reading, deliveredAt: startDate, settings: AlertSettings())
    }

    func testHeatAlertsPassOnceTheBatteryIsClearlyCooler() {
        for kind in [BatteryAlert.Kind.warm, .overheated] {
            XCTAssertFalse(isResolved(kind, by: reading(temperature: 34)))
            XCTAssertTrue(isResolved(kind, by: reading(temperature: 33.9)))
        }
    }

    func testWarmAndHighlyChargedPassesWhenEitherEnds() {
        XCTAssertFalse(isResolved(.highChargeHeat, by: reading(charge: 90, temperature: 30)))
        XCTAssertTrue(isResolved(.highChargeHeat, by: reading(charge: 90, temperature: 28)))
        XCTAssertTrue(isResolved(.highChargeHeat, by: reading(charge: 80, temperature: 32)))
    }

    func testChargeAlertsPassWhenTheAdviceIsFollowed() {
        XCTAssertFalse(isResolved(.lowCharge, by: reading(charge: 25)))
        XCTAssertTrue(isResolved(.lowCharge, by: reading(charge: 25, pluggedIn: true)))
        XCTAssertFalse(isResolved(.fullForTooLong, by: reading(charge: 90, pluggedIn: true)))
        XCTAssertTrue(isResolved(.fullForTooLong, by: reading(charge: 90)))
        XCTAssertTrue(isResolved(.chargedEnough, by: reading(charge: 80)))
    }

    func testFastDrainPassesAfterHalfAnHour() {
        XCTAssertFalse(isResolved(.fastDrain, by: reading(minute: 29)))
        XCTAssertTrue(isResolved(.fastDrain, by: reading(minute: 30)))
    }

    func testAgeingStaysUntilDismissed() {
        XCTAssertFalse(isResolved(.fastAging, by: reading(minute: 5000)))
    }
}
