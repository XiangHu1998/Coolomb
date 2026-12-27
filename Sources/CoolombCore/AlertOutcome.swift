import Foundation

public extension BatteryAlert.Kind {
    /// A little below the threshold, so an alert does not come and go around it.
    private static let coolingMargin = 1.0
    private static let fastDrainLifetime: TimeInterval = 30 * 60

    /// Whether the cause has passed, so the window can stop showing the alert.
    /// - Parameter lastHeldAt: when the alert's rule last found its condition true.
    func isResolved(by reading: BatteryReading, lastHeldAt: Date, settings: AlertSettings) -> Bool {
        switch self {
        case .warm, .overheated:
            reading.temperatureCelsius < settings.warmCelsius - Self.coolingMargin
        case .highChargeHeat:
            !WearReport.isHighCharge(reading.chargePercent)
                || reading.temperatureCelsius < WearReport.warmCelsius - Self.coolingMargin
        case .fastDrain:
            reading.isPluggedIn || reading.date.timeIntervalSince(lastHeldAt) >= Self.fastDrainLifetime
        case .lowCharge:
            reading.isPluggedIn
        case .chargedEnough:
            !reading.isPluggedIn
        case .fullForTooLong:
            !reading.isPluggedIn || reading.chargePercent <= FullForTooLongRule.highPercent
        case .fastAging, .weeklyReport:
            // Slow news: it stays until the person has seen it.
            false
        }
    }
}
