import Foundation

public struct TemperatureRule: AlertRule {
    private let threshold: Double
    private let alert: (Double) -> BatteryAlert
    private var condition: SustainedCondition

    public static func warm(threshold: Double) -> TemperatureRule {
        TemperatureRule(threshold: threshold, duration: 5 * 60) { temperature in
            BatteryAlert(
                kind: .warm,
                title: String(localized: "Battery is warm"),
                message: String(localized: "The battery has reached \(DisplayFormat.celsius(temperature)). Move to a cooler spot and lighten the load.")
            )
        }
    }

    public static func overheated(threshold: Double) -> TemperatureRule {
        TemperatureRule(threshold: threshold, duration: 60) { temperature in
            BatteryAlert(
                kind: .overheated,
                title: String(localized: "Battery is overheating"),
                message: String(localized: "The battery has reached \(DisplayFormat.celsius(temperature)). Cool it down now, and unplug it if you can.")
            )
        }
    }

    private init(threshold: Double, duration: TimeInterval, alert: @escaping (Double) -> BatteryAlert) {
        self.threshold = threshold
        self.alert = alert
        condition = SustainedCondition(duration: duration, longestGap: 2 * 60)
    }

    public mutating func evaluate(_ reading: BatteryReading) -> BatteryAlert? {
        let isHot = reading.temperatureCelsius >= threshold
        guard condition.update(isTrue: isHot, at: reading.date) else { return nil }
        return alert(reading.temperatureCelsius)
    }
}
