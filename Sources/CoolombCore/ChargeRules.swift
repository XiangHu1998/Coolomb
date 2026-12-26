import Foundation

public struct LowChargeRule: AlertRule {
    private let threshold: Int

    public init(threshold: Int) {
        self.threshold = threshold
    }

    public mutating func evaluate(_ reading: BatteryReading) -> BatteryAlert? {
        guard !reading.isPluggedIn, reading.chargePercent <= threshold else { return nil }
        return BatteryAlert(
            kind: .lowCharge,
            title: String(localized: "Time to charge"),
            message: String(localized: "\(DisplayFormat.percent(Double(reading.chargePercent))) left. Plugging in now avoids a deep discharge.")
        )
    }
}

/// For Macs without a system charge limit: asks the person to unplug.
public struct ChargedEnoughRule: AlertRule {
    private let limit: Int

    public init(limit: Int) {
        self.limit = limit
    }

    public mutating func evaluate(_ reading: BatteryReading) -> BatteryAlert? {
        guard reading.isCharging, reading.chargePercent >= limit else { return nil }
        return BatteryAlert(
            kind: .chargedEnough,
            title: String(localized: "You can unplug now"),
            message: String(localized: "Charged to \(DisplayFormat.percent(Double(reading.chargePercent))). Stopping around \(DisplayFormat.percent(Double(limit))) is easier on the battery.")
        )
    }
}

public struct FullForTooLongRule: AlertRule {
    private static let fullPercent = 95
    private static let suggestedLimit = 80.0

    private let hours: Double
    private var condition: SustainedCondition

    /// Time asleep counts too: a plugged-in Mac stays full overnight.
    public init(hours: Double) {
        self.hours = hours
        condition = SustainedCondition(duration: hours * 3600)
    }

    public mutating func evaluate(_ reading: BatteryReading) -> BatteryAlert? {
        let isFull = reading.isPluggedIn && reading.chargePercent >= Self.fullPercent
        guard condition.update(isTrue: isFull, at: reading.date) else { return nil }
        return BatteryAlert(
            kind: .fullForTooLong,
            title: String(localized: "Full for too long"),
            message: String(localized: "Plugged in at full charge for over \(DisplayFormat.number(hours)) hours. Set the charge limit to \(DisplayFormat.percent(Self.suggestedLimit)) in Battery settings.")
        )
    }
}
