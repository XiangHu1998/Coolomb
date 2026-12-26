import Foundation

public struct BatterySample: Equatable, Codable, Sendable {
    public let date: Date
    public let chargePercent: Int
    public let temperatureCelsius: Double
}

/// What the app remembers: frequent samples for two weeks, one health record a day for good.
public struct BatteryHistory: Equatable, Codable, Sendable {
    private static let sampleInterval: TimeInterval = 10 * 60
    private static let sampleLifetime: TimeInterval = 14 * 24 * 3600

    public private(set) var samples: [BatterySample] = []
    public private(set) var healthRecords: [HealthRecord] = []

    public init() {}

    /// Returns whether anything was recorded, so the caller knows when to save.
    public mutating func record(_ reading: BatteryReading, calendar: Calendar = .current) -> Bool {
        let addedSample = recordSample(reading)
        let addedHealth = recordHealth(reading, calendar: calendar)
        return addedSample || addedHealth
    }

    private mutating func recordSample(_ reading: BatteryReading) -> Bool {
        if let last = samples.last, reading.date.timeIntervalSince(last.date) < Self.sampleInterval { return false }
        samples.append(BatterySample(
            date: reading.date,
            chargePercent: reading.chargePercent,
            temperatureCelsius: reading.temperatureCelsius
        ))
        let cutoff = reading.date.addingTimeInterval(-Self.sampleLifetime)
        samples.removeAll { $0.date < cutoff }
        return true
    }

    private mutating func recordHealth(_ reading: BatteryReading, calendar: Calendar) -> Bool {
        if let last = healthRecords.last, calendar.isDate(last.date, inSameDayAs: reading.date) { return false }
        healthRecords.append(HealthRecord(
            date: reading.date,
            healthPercent: reading.healthPercent,
            cycleCount: reading.cycleCount
        ))
        return true
    }
}
