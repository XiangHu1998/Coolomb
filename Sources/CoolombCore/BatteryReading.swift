import Foundation

/// One snapshot of the battery, in human units.
public struct BatteryReading: Equatable, Sendable {
    public let date: Date
    public let chargePercent: Int
    public let isPluggedIn: Bool
    public let isCharging: Bool
    public let temperatureCelsius: Double
    public let cycleCount: Int
    public let healthPercent: Double
    /// Positive while charging, negative while discharging.
    public let powerWatts: Double

    public init(
        date: Date,
        chargePercent: Int,
        isPluggedIn: Bool,
        isCharging: Bool,
        temperatureCelsius: Double,
        cycleCount: Int,
        healthPercent: Double,
        powerWatts: Double
    ) {
        self.date = date
        self.chargePercent = chargePercent
        self.isPluggedIn = isPluggedIn
        self.isCharging = isCharging
        self.temperatureCelsius = temperatureCelsius
        self.cycleCount = cycleCount
        self.healthPercent = healthPercent
        self.powerWatts = powerWatts
    }
}

public protocol BatteryReader {
    func read() throws -> BatteryReading
}
