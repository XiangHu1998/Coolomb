import Foundation

/// One snapshot of the battery, in human units.
public struct BatteryReading: Equatable, Sendable {
    public let date: Date
    public let chargePercent: Int
    public let isPluggedIn: Bool
    public let isCharging: Bool
    public let temperatureCelsius: Double
    public let cycleCount: Int
    /// What a full charge holds now.
    public let capacityMilliampHours: Int
    /// What a full charge held when the battery was new.
    public let designCapacityMilliampHours: Int
    /// Positive while charging, negative while discharging.
    public let powerWatts: Double

    public init(
        date: Date,
        chargePercent: Int,
        isPluggedIn: Bool,
        isCharging: Bool,
        temperatureCelsius: Double,
        cycleCount: Int,
        capacityMilliampHours: Int,
        designCapacityMilliampHours: Int,
        powerWatts: Double
    ) {
        self.date = date
        self.chargePercent = chargePercent
        self.isPluggedIn = isPluggedIn
        self.isCharging = isCharging
        self.temperatureCelsius = temperatureCelsius
        self.cycleCount = cycleCount
        self.capacityMilliampHours = capacityMilliampHours
        self.designCapacityMilliampHours = designCapacityMilliampHours
        self.powerWatts = powerWatts
    }

    public var healthPercent: Double {
        Double(capacityMilliampHours) / Double(designCapacityMilliampHours) * 100
    }
}

public protocol BatteryReader {
    func read() throws -> BatteryReading
}
