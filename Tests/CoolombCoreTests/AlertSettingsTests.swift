import XCTest
@testable import CoolombCore

final class AlertSettingsTests: XCTestCase {
    func testSettingsSavedByAnOlderVersionAreKept() throws {
        let saved = Data(#"{"warmCelsius": 33, "lowChargePercent": 20}"#.utf8)
        let settings = try JSONDecoder().decode(AlertSettings.self, from: saved)
        XCTAssertEqual(settings.warmCelsius, 33)
        XCTAssertEqual(settings.lowChargePercent, 20)
        XCTAssertTrue(settings.warnsAboutHeatAtHighCharge)
    }

    func testSettingsSurviveSaving() throws {
        var settings = AlertSettings()
        settings.fullHours = 6
        settings.warnsAboutHeatAtHighCharge = false
        let copy = try JSONDecoder().decode(AlertSettings.self, from: JSONEncoder().encode(settings))
        XCTAssertEqual(copy, settings)
    }
}
