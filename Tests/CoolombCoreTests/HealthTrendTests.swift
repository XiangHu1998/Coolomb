import XCTest
@testable import CoolombCore

final class HealthTrendTests: XCTestCase {
    private func records(days: Int, cycles: Int = 100, health: (Int) -> Double) -> [HealthRecord] {
        (0..<days).map { day in
            HealthRecord(
                date: startDate.addingTimeInterval(Double(day) * 24 * 3600),
                healthPercent: health(day),
                cycleCount: cycles
            )
        }
    }

    func testReferenceFollowsAppleDesignTarget() {
        XCTAssertEqual(HealthTrend.expectedHealth(atCycle: 0), 100)
        XCTAssertEqual(HealthTrend.expectedHealth(atCycle: 1000), 80)
    }

    func testTooLittleHistoryIsQuiet() {
        XCTAssertNil(HealthTrend(records: []).alert)
        XCTAssertNil(HealthTrend(records: records(days: 6) { _ in 70 }).alert)
    }

    func testHealthFarBelowTheReferenceIsReported() {
        // 100 cycles suggests 98%.
        XCTAssertEqual(HealthTrend(records: records(days: 7) { _ in 92 }).alert?.kind, .fastAging)
        XCTAssertNil(HealthTrend(records: records(days: 7) { _ in 94 }).alert)
    }

    func testFastMonthlyDropIsReported() throws {
        let trend = HealthTrend(records: records(days: 40) { 100 - Double($0) * 0.1 })
        XCTAssertEqual(try XCTUnwrap(trend.monthlyDrop), 3, accuracy: 0.11)
        XCTAssertEqual(trend.alert?.kind, .fastAging)
    }

    func testDailyNoiseIsQuiet() {
        let noisy = records(days: 60) { $0.isMultiple(of: 7) ? 95 : 98 }
        XCTAssertNil(HealthTrend(records: noisy).alert)
    }
}
