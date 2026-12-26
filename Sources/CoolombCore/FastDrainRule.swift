import Foundation

public struct FastDrainRule: AlertRule {
    private static let window: TimeInterval = 15 * 60
    private static let longestGap: TimeInterval = 2 * 60

    private let percentPerHour: Double
    private var readings: [BatteryReading] = []

    public init(percentPerHour: Double) {
        self.percentPerHour = percentPerHour
    }

    public mutating func evaluate(_ reading: BatteryReading) -> BatteryAlert? {
        remember(reading)
        guard let rate = drainRate(), rate >= percentPerHour else { return nil }
        return BatteryAlert(
            kind: .fastDrain,
            title: "掉电过快",
            message: String(
                format: "当前约每小时掉电 %.0f%%，功率 %.0f W。请在“活动监视器”的“能耗”中检查高耗电应用。",
                rate, abs(reading.powerWatts)
            )
        )
    }

    private mutating func remember(_ reading: BatteryReading) {
        guard !reading.isPluggedIn else {
            readings.removeAll()
            return
        }
        if let last = readings.last, reading.date.timeIntervalSince(last.date) > Self.longestGap {
            readings.removeAll()
        }
        readings.append(reading)
        // Keep one reading at or before the start of the window, so the window is fully covered.
        while readings.count > 2, reading.date.timeIntervalSince(readings[1].date) >= Self.window {
            readings.removeFirst()
        }
    }

    private func drainRate() -> Double? {
        guard let first = readings.first, let last = readings.last else { return nil }
        let elapsed = last.date.timeIntervalSince(first.date)
        guard elapsed >= Self.window else { return nil }
        return Double(first.chargePercent - last.chargePercent) / (elapsed / 3600)
    }
}
