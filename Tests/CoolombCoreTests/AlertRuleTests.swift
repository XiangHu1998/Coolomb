import XCTest
@testable import CoolombCore

final class AlertRuleTests: XCTestCase {
    func testWarmBatteryIsReportedAfterFiveMinutes() {
        var rule = TemperatureRule.warm(threshold: 35)
        let minutes = rule.reportingMinutes(0...6) { reading(minute: $0, temperature: 35) }
        XCTAssertEqual(minutes, [5, 6])
    }

    func testCoolingDownRestartsTheClock() {
        var rule = TemperatureRule.warm(threshold: 35)
        let minutes = rule.reportingMinutes(0...9) { reading(minute: $0, temperature: $0 == 4 ? 34.9 : 36) }
        XCTAssertEqual(minutes, [])
    }

    func testSleepRestartsTheTemperatureClock() {
        var rule = TemperatureRule.warm(threshold: 35)
        XCTAssertNil(rule.evaluate(reading(minute: 0, temperature: 36)))
        XCTAssertNil(rule.evaluate(reading(minute: 60, temperature: 36)))
    }

    func testOverheatingIsReportedAfterOneMinute() {
        var rule = TemperatureRule.overheated(threshold: 40)
        let minutes = rule.reportingMinutes(0...1) { reading(minute: $0, temperature: 41) }
        XCTAssertEqual(minutes, [1])
    }

    func testFastDrainNeedsAFullWindow() {
        var rule = FastDrainRule(percentPerHour: 25)
        // 0.5% a minute is 30% an hour.
        let minutes = rule.reportingMinutes(0...16) { reading(minute: $0, charge: 90 - Int($0 / 2)) }
        XCTAssertEqual(minutes, [15, 16])
    }

    func testNormalDrainIsQuiet() {
        var rule = FastDrainRule(percentPerHour: 25)
        // 0.2% a minute is 12% an hour.
        let minutes = rule.reportingMinutes(0...60) { reading(minute: $0, charge: 90 - Int($0 / 5)) }
        XCTAssertEqual(minutes, [])
    }

    func testPluggingInForgetsTheDrain() {
        var rule = FastDrainRule(percentPerHour: 25)
        let minutes = rule.reportingMinutes(0...20) {
            reading(minute: $0, charge: 90 - Int($0 / 2), pluggedIn: $0 == 10)
        }
        XCTAssertEqual(minutes, [])
    }

    func testLowChargeIsReportedOnlyOnBattery() {
        var rule = LowChargeRule(threshold: 30)
        XCTAssertNil(rule.evaluate(reading(charge: 31)))
        XCTAssertEqual(rule.evaluate(reading(charge: 30))?.kind, .lowCharge)
        XCTAssertNil(rule.evaluate(reading(charge: 20, pluggedIn: true)))
    }

    func testReachingTheLimitIsReportedOnlyWhileCharging() {
        var rule = ChargedEnoughRule(limit: 80)
        XCTAssertNil(rule.evaluate(reading(charge: 79, pluggedIn: true, charging: true)))
        XCTAssertEqual(rule.evaluate(reading(charge: 80, pluggedIn: true, charging: true))?.kind, .chargedEnough)
        XCTAssertNil(rule.evaluate(reading(charge: 80, pluggedIn: true)))
    }

    func testFullForTooLongCountsTimeAsleep() {
        var rule = FullForTooLongRule(hours: 4)
        XCTAssertNil(rule.evaluate(reading(minute: 0, charge: 100, pluggedIn: true)))
        XCTAssertNil(rule.evaluate(reading(minute: 239, charge: 100, pluggedIn: true)))
        XCTAssertEqual(rule.evaluate(reading(minute: 240, charge: 100, pluggedIn: true))?.kind, .fullForTooLong)
    }

    func testUnpluggingResetsTheFullClock() {
        var rule = FullForTooLongRule(hours: 4)
        XCTAssertNil(rule.evaluate(reading(minute: 0, charge: 100, pluggedIn: true)))
        XCTAssertNil(rule.evaluate(reading(minute: 200, charge: 99)))
        XCTAssertNil(rule.evaluate(reading(minute: 260, charge: 100, pluggedIn: true)))
    }

    func testAMacHeldAtNinetyPercentIsReported() {
        var rule = FullForTooLongRule(hours: 4)
        XCTAssertNil(rule.evaluate(reading(minute: 0, charge: 90, pluggedIn: true)))
        XCTAssertEqual(rule.evaluate(reading(minute: 240, charge: 90, pluggedIn: true))?.kind, .fullForTooLong)
    }

    func testAMacHeldAtEightyFivePercentIsQuiet() {
        var rule = FullForTooLongRule(hours: 4)
        XCTAssertNil(rule.evaluate(reading(minute: 0, charge: 85, pluggedIn: true)))
        XCTAssertNil(rule.evaluate(reading(minute: 240, charge: 85, pluggedIn: true)))
    }

    func testWarmthAtHighChargeIsReportedAfterHalfAnHour() {
        var rule = HighChargeHeatRule()
        let minutes = rule.reportingMinutes(0...31) { reading(minute: $0, charge: 81, temperature: 30) }
        XCTAssertEqual(minutes, [30, 31])
    }

    func testWarmthAtTheChargeLimitIsQuiet() {
        var rule = HighChargeHeatRule()
        XCTAssertEqual(rule.reportingMinutes(0...60) { reading(minute: $0, charge: 80, temperature: 32) }, [])
        XCTAssertEqual(rule.reportingMinutes(61...120) { reading(minute: $0, charge: 95, temperature: 29.9) }, [])
    }
}
