import XCTest
@testable import CoolombCore

final class PowerStateTests: XCTestCase {
    func testRunsOnBatteryWhenUnplugged() {
        XCTAssertEqual(reading(pluggedIn: false).powerState, .onBattery)
    }

    func testChargesWhenTheBatteryTakesPower() {
        XCTAssertEqual(reading(pluggedIn: true, charging: true).powerState, .charging)
    }

    func testStaysPluggedInWhenHeldAtTheChargeLimit() {
        XCTAssertEqual(reading(charge: 80, pluggedIn: true, charging: false).powerState, .pluggedIn)
    }
}
