import XCTest
@testable import CoolombCore

final class BatteryHistoryTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    func testSamplesAreTenMinutesApart() {
        var history = BatteryHistory()
        for minute in 0...20 {
            _ = history.record(reading(minute: Double(minute)), calendar: calendar)
        }
        XCTAssertEqual(history.samples.count, 3)
    }

    func testHealthIsRecordedOnceADay() {
        var history = BatteryHistory()
        for day in 0..<3 {
            _ = history.record(reading(minute: Double(day) * 1440), calendar: calendar)
            _ = history.record(reading(minute: Double(day) * 1440 + 15), calendar: calendar)
        }
        XCTAssertEqual(history.healthRecords.count, 3)
    }

    func testOldSamplesGoButHealthStays() {
        var history = BatteryHistory()
        _ = history.record(reading(minute: 0), calendar: calendar)
        _ = history.record(reading(minute: 15 * 1440), calendar: calendar)
        XCTAssertEqual(history.samples.count, 1)
        XCTAssertEqual(history.healthRecords.count, 2)
    }

    func testReportsWhetherAnythingWasRecorded() {
        var history = BatteryHistory()
        XCTAssertTrue(history.record(reading(minute: 0), calendar: calendar))
        XCTAssertFalse(history.record(reading(minute: 1), calendar: calendar))
    }
}
