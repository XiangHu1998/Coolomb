import Foundation
@testable import CoolombCore

let startDate = Date(timeIntervalSinceReferenceDate: 800_000_000)

func reading(
    minute: Double = 0,
    charge: Int = 60,
    pluggedIn: Bool = false,
    charging: Bool = false,
    temperature: Double = 28,
    power: Double = -10
) -> BatteryReading {
    BatteryReading(
        date: startDate.addingTimeInterval(minute * 60),
        chargePercent: charge,
        isPluggedIn: pluggedIn,
        isCharging: charging,
        temperatureCelsius: temperature,
        cycleCount: 100,
        capacityMilliampHours: 5700,
        designCapacityMilliampHours: 6000,
        powerWatts: power
    )
}

extension AlertRule {
    /// Feeds one reading a minute and returns the minutes at which the rule reported.
    mutating func reportingMinutes(
        _ minutes: ClosedRange<Int>,
        reading makeReading: (Double) -> BatteryReading
    ) -> [Int] {
        minutes.filter { evaluate(makeReading(Double($0))) != nil }
    }
}
