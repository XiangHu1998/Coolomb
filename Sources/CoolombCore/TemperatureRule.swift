import Foundation

public struct TemperatureRule: AlertRule {
    private let threshold: Double
    private let alert: (Double) -> BatteryAlert
    private var condition: SustainedCondition

    public static func warm(threshold: Double) -> TemperatureRule {
        TemperatureRule(threshold: threshold, duration: 5 * 60) { temperature in
            BatteryAlert(
                kind: .warm,
                title: "电池温度偏高",
                message: "电池已达到 \(temperature.formattedDegrees)，请移到通风处，并减轻负载。"
            )
        }
    }

    public static func overheated(threshold: Double) -> TemperatureRule {
        TemperatureRule(threshold: threshold, duration: 60) { temperature in
            BatteryAlert(
                kind: .overheated,
                title: "电池过热",
                message: "电池已达到 \(temperature.formattedDegrees)，请立即降温，方便的话先拔掉电源。"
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

private extension Double {
    var formattedDegrees: String { String(format: "%.1f°C", self) }
}
