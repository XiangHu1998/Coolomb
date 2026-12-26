import Foundation

/// The maximum capacity and condition that macOS itself shows.
/// macOS smooths this figure, so it differs slightly from the raw capacity ratio.
public struct SystemHealthReport: Equatable, Sendable {
    public let maximumCapacityPercent: Int
    public let condition: String

    public init(maximumCapacityPercent: Int, condition: String) {
        self.maximumCapacityPercent = maximumCapacityPercent
        self.condition = condition
    }

    /// Starts `system_profiler`, which takes about a second: call it off the main actor.
    public static func load() throws -> SystemHealthReport {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/system_profiler")
        process.arguments = ["SPPowerDataType", "-json"]
        let output = Pipe()
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        try process.run()
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return try parse(data)
    }

    static func parse(_ data: Data) throws -> SystemHealthReport {
        let root = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let sections = root?["SPPowerDataType"] as? [[String: Any]] ?? []
        for section in sections {
            guard let health = section["sppower_battery_health_info"] as? [String: Any],
                  let text = health["sppower_battery_health_maximum_capacity"] as? String,
                  let percent = Int(text.trimmingCharacters(in: CharacterSet(charactersIn: "% ")))
            else { continue }
            return SystemHealthReport(
                maximumCapacityPercent: percent,
                condition: health["sppower_battery_health"] as? String ?? ""
            )
        }
        throw BatteryReadError.missingValue("Maximum Capacity")
    }
}
