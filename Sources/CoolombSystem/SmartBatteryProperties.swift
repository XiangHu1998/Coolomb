import CoolombCore
import Foundation

public enum BatteryReadError: LocalizedError, Equatable {
    case noBattery
    case missingValue(String)
    case implausibleTemperature(Double)

    public var errorDescription: String? {
        switch self {
        case .noBattery: String(localized: "No battery was found.")
        case .missingValue(let key): String(localized: "macOS did not provide a battery value: \(key).")
        case .implausibleTemperature(let value): String(localized: "The battery temperature reading looks wrong: \(DisplayFormat.celsius(value)).")
        }
    }
}

/// Translates the raw AppleSmartBattery registry values of an Apple silicon Mac.
struct SmartBatteryProperties {
    private let values: [String: Any]

    init(_ values: [String: Any]) {
        self.values = values
    }

    func reading(at date: Date) throws -> BatteryReading {
        let volts = Double(try integer("Voltage")) / 1000
        // Stored as an unsigned number; int64Value restores the sign.
        let amperes = Double(try integer("Amperage")) / 1000
        let designCapacity = Int(try integer("DesignCapacity"))
        guard designCapacity > 0 else { throw BatteryReadError.missingValue("DesignCapacity") }
        return BatteryReading(
            date: date,
            chargePercent: Int(try integer("CurrentCapacity")),
            isPluggedIn: try flag("ExternalConnected"),
            isCharging: try flag("IsCharging"),
            temperatureCelsius: try temperature(),
            cycleCount: Int(try integer("CycleCount")),
            capacityMilliampHours: Int(try integer("NominalChargeCapacity")),
            designCapacityMilliampHours: designCapacity,
            powerWatts: volts * amperes
        )
    }

    /// Reported in tenths of a kelvin; checked against the battery's own sensors on an M3 Max.
    private func temperature() throws -> Double {
        let celsius = Double(try integer("Temperature")) / 10 - 273.15
        guard (-30...100).contains(celsius) else { throw BatteryReadError.implausibleTemperature(celsius) }
        return celsius
    }

    private func integer(_ key: String) throws -> Int64 {
        guard let number = values[key] as? NSNumber else { throw BatteryReadError.missingValue(key) }
        return number.int64Value
    }

    private func flag(_ key: String) throws -> Bool {
        guard let number = values[key] as? NSNumber else { throw BatteryReadError.missingValue(key) }
        return number.boolValue
    }
}
