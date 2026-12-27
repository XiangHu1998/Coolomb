import XCTest
@testable import CoolombCore

final class AlertMonitorTests: XCTestCase {
    private func kinds(_ alerts: [BatteryAlert]) -> [BatteryAlert.Kind] { alerts.map(\.kind) }

    func testSameAlertWaitsForTheCooldown() {
        var monitor = AlertMonitor(rules: [LowChargeRule(threshold: 30)])
        XCTAssertEqual(kinds(monitor.process(reading(minute: 0, charge: 25))), [.lowCharge])
        XCTAssertEqual(kinds(monitor.process(reading(minute: 119, charge: 20))), [])
        XCTAssertEqual(kinds(monitor.process(reading(minute: 120, charge: 20))), [.lowCharge])
    }

    func testOverheatingReplacesTheWarmAlert() {
        var monitor = AlertMonitor(rules: AlertSettings().makeRules())
        var delivered: [BatteryAlert.Kind] = []
        for minute in 0...5 {
            delivered += kinds(monitor.process(reading(minute: Double(minute), temperature: 42)))
        }
        XCTAssertEqual(delivered, [.overheated])
    }

    func testSnoozeHoldsAlertsBackUntilItEnds() {
        var monitor = AlertMonitor(rules: [LowChargeRule(threshold: 30)])
        monitor.snooze(until: startDate.addingTimeInterval(600))
        XCTAssertEqual(kinds(monitor.process(reading(minute: 0, charge: 25))), [])
        XCTAssertEqual(kinds(monitor.process(reading(minute: 10, charge: 25))), [.lowCharge])
    }

    func testHealthAlertIsRepeatedOnlyWeekly() {
        var monitor = AlertMonitor(rules: [])
        let aging = BatteryAlert(kind: .fastAging, title: "", message: "")
        let week = 7.0 * 24 * 60
        XCTAssertEqual(monitor.process(reading(minute: 0), others: [aging]), [aging])
        XCTAssertEqual(monitor.process(reading(minute: week - 1), others: [aging]), [])
        XCTAssertEqual(monitor.process(reading(minute: week), others: [aging]), [aging])
    }

    func testCooldownAndSnoozeSurviveARestart() throws {
        var monitor = AlertMonitor(rules: [LowChargeRule(threshold: 30)])
        _ = monitor.process(reading(minute: 0, charge: 25))
        monitor.snooze(until: startDate.addingTimeInterval(150 * 60))

        let saved = try JSONEncoder().encode(monitor.memory)
        let memory = try JSONDecoder().decode(AlertMemory.self, from: saved)
        var restarted = AlertMonitor(rules: [LowChargeRule(threshold: 30)], memory: memory)

        XCTAssertEqual(kinds(restarted.process(reading(minute: 60, charge: 25))), [])
        XCTAssertEqual(kinds(restarted.process(reading(minute: 130, charge: 25))), [])
        XCTAssertEqual(kinds(restarted.process(reading(minute: 150, charge: 25))), [.lowCharge])
    }

    func testWarmAlertReplacesTheHighChargeOne() {
        var monitor = AlertMonitor(rules: AlertSettings().makeRules())
        var delivered: [BatteryAlert.Kind] = []
        for minute in 0...40 {
            delivered += kinds(monitor.process(reading(minute: Double(minute), charge: 85, temperature: 36)))
        }
        XCTAssertEqual(delivered, [.warm])
    }

    func testAnAlertStaysActiveWhileItWaitsForTheCooldown() {
        var monitor = AlertMonitor(rules: [LowChargeRule(threshold: 30)])
        _ = monitor.process(reading(minute: 0, charge: 25))
        XCTAssertEqual(monitor.process(reading(minute: 60, charge: 25)), [])
        XCTAssertEqual(monitor.active, [.lowCharge])
        _ = monitor.process(reading(minute: 61, charge: 60))
        XCTAssertEqual(monitor.active, [])
    }

    func testMutedAlertsAreNotDelivered() {
        var monitor = AlertMonitor(rules: [LowChargeRule(threshold: 30)])
        XCTAssertEqual(kinds(monitor.process(reading(minute: 0, charge: 25), muted: [.lowCharge])), [])
        XCTAssertEqual(kinds(monitor.process(reading(minute: 1, charge: 25))), [.lowCharge])
    }
}
