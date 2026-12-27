import Foundation

/// Warmth matters more when the battery is highly charged, so this reports earlier than the warm alert.
public struct HighChargeHeatRule: AlertRule {
    private var condition = SustainedCondition(duration: 30 * 60, longestGap: 5 * 60)

    public init() {}

    public mutating func evaluate(_ reading: BatteryReading) -> BatteryAlert? {
        let isStrained = reading.chargePercent > WearReport.highChargePercent
            && reading.temperatureCelsius >= WearReport.warmCelsius
        guard condition.update(isTrue: isStrained, at: reading.date) else { return nil }
        let charge = DisplayFormat.percent(Double(reading.chargePercent))
        let temperature = DisplayFormat.celsius(reading.temperatureCelsius)
        let limit = DisplayFormat.percent(Double(WearReport.highChargePercent))
        return BatteryAlert(
            kind: .highChargeHeat,
            title: String(localized: "Warm and highly charged"),
            message: String(localized: "The battery is at \(charge) and \(temperature). Together these wear it faster. Cool the Mac, or run on battery until it is at \(limit).")
        )
    }
}
