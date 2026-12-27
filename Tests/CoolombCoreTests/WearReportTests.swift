import XCTest
@testable import CoolombCore

final class WearReportTests: XCTestCase {
    private func sample(_ minute: Double, charge: Int = 60, temperature: Double = 25) -> BatterySample {
        BatterySample(
            date: startDate.addingTimeInterval(minute * 60), chargePercent: charge, temperatureCelsius: temperature
        )
    }

    private func report(_ samples: [BatterySample]) -> WearReport? {
        WearReport(samples: samples, endingAt: samples.last?.date ?? startDate)
    }

    func testMeasuresTimeWarmAndHighlyCharged() throws {
        let report = try XCTUnwrap(report([
            sample(0, temperature: 30), sample(10, charge: 83), sample(20, charge: 82), sample(30), sample(40)
        ]))
        XCTAssertEqual(report.warmShare, 0.25)
        XCTAssertEqual(report.highChargeShare, 0.25)
        XCTAssertEqual(report.recordedTime, 40 * 60)
    }

    func testLeavesOutTimeAsleep() throws {
        let report = try XCTUnwrap(report([sample(0, charge: 100), sample(480, charge: 100), sample(490)]))
        XCTAssertEqual(report.recordedTime, 10 * 60)
    }

    func testNeedsTwoReadings() {
        XCTAssertNil(report([]))
        XCTAssertNil(report([sample(0)]))
    }

    func testNamesTheFactorThatTookMoreTime() {
        XCTAssertEqual(report([sample(0, temperature: 33), sample(10)])?.mainFactor, .heat)
        XCTAssertEqual(report([sample(0, charge: 95), sample(10)])?.mainFactor, .highCharge)
        XCTAssertEqual(report([sample(0), sample(10)])?.mainFactor, .neither)
    }

    func testSummaryWaitsForAWholeWeek() {
        let minutes = { (days: Double) in stride(from: 0, through: days * 1440, by: 10) }
        XCTAssertNil(report(minutes(5).map { self.sample($0) })?.summary)
        XCTAssertEqual(report(minutes(7).map { self.sample($0) })?.summary?.kind, .weeklyReport)
    }
}
