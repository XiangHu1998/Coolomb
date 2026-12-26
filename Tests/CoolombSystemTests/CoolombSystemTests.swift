import CoolombCore
import XCTest
@testable import CoolombSystem

final class CoolombSystemTests: XCTestCase {
    /// Values read from an M3 Max MacBook Pro running macOS 26.6.2.
    private let recorded: [String: Any] = [
        "Temperature": 3023,
        "CycleCount": 196,
        "DesignCapacity": 6249,
        "NominalChargeCapacity": 5231,
        "CurrentCapacity": 100,
        "IsCharging": false,
        "ExternalConnected": false,
        "Voltage": 12775,
        "Amperage": NSNumber(value: UInt64(18_446_744_073_709_550_964))
    ]

    func testRecordedValuesAreTranslated() throws {
        let reading = try SmartBatteryProperties(recorded).reading(at: Date())
        XCTAssertEqual(reading.temperatureCelsius, 29.15, accuracy: 0.001)
        XCTAssertEqual(reading.healthPercent, 83.7, accuracy: 0.05)
        XCTAssertEqual(reading.powerWatts, -8.33, accuracy: 0.01)
        XCTAssertEqual(reading.chargePercent, 100)
        XCTAssertEqual(reading.cycleCount, 196)
        XCTAssertEqual(reading.capacityMilliampHours, 5231)
        XCTAssertEqual(reading.designCapacityMilliampHours, 6249)
        XCTAssertFalse(reading.isPluggedIn)
    }

    func testChargeLimitAlwaysOffersNoLimitAndTheCurrentValue() {
        let state = ChargeLimitState(options: [90, 80], current: 85)
        XCTAssertEqual(state.options, [80, 85, 90, 100])
    }

    func testMissingValueIsNamed() {
        var values = recorded
        values["CycleCount"] = nil
        XCTAssertThrowsError(try SmartBatteryProperties(values).reading(at: Date())) {
            XCTAssertEqual($0 as? BatteryReadError, .missingValue("CycleCount"))
        }
    }

    func testImplausibleTemperatureIsRejected() {
        var values = recorded
        values["Temperature"] = 0
        XCTAssertThrowsError(try SmartBatteryProperties(values).reading(at: Date()))
    }

    func testSystemHealthIsParsed() throws {
        let json = """
        {"SPPowerDataType":[{"_name":"spbattery_information","sppower_battery_health_info":
        {"sppower_battery_cycle_count":196,"sppower_battery_health":"Good",
        "sppower_battery_health_maximum_capacity":"85%"}}]}
        """
        let report = try SystemHealthReport.parse(Data(json.utf8))
        XCTAssertEqual(report.maximumCapacityPercent, 85)
    }

    func testHistorySurvivesARoundTrip() throws {
        let store = FileHistoryStore(file: temporaryFile())
        var history = try store.load()
        _ = history.record(try SmartBatteryProperties(recorded).reading(at: Date()))
        try store.save(history)
        let loaded = try store.load()
        XCTAssertEqual(loaded.healthRecords.first?.cycleCount, 196)
        XCTAssertEqual(loaded.samples.count, 1)
    }

    func testUnreadableHistoryIsSetAside() throws {
        let file = temporaryFile()
        let folder = file.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("broken".utf8).write(to: file)
        XCTAssertEqual(try FileHistoryStore(file: file).load(), BatteryHistory())
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: folder.path).count, 1)
        XCTAssertFalse(FileManager.default.fileExists(atPath: file.path))
    }

    private func temporaryFile() -> URL {
        FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString)/history.json")
    }
}
