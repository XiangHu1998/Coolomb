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
        let drain = DisplayFormat.percent(rate)
        let watts = DisplayFormat.number(abs(reading.powerWatts))
        return BatteryAlert(
            kind: .fastDrain,
            title: String(localized: "Battery is draining fast"),
            message: String(localized: "Losing about \(drain) an hour at \(watts) W. Check Energy in Activity Monitor for power-hungry apps.")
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
