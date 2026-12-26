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
            title: "该充电了",
            message: "电量剩 \(reading.chargePercent)%，现在接上电源可以避免深度放电。"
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
            title: "可以拔掉电源了",
            message: "电量已到 \(reading.chargePercent)%，停在 \(limit)% 左右更有利于电池寿命。"
        )
    }
}

public struct FullForTooLongRule: AlertRule {
    private static let fullPercent = 95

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
            title: "满电时间过长",
            message: String(format: "已经满电插着超过 %g 小时，建议在电池设置中把充电上限设为 80%%。", hours)
        )
    }
}
