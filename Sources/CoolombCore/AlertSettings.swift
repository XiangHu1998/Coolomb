import Foundation

/// The thresholds a person can change. Defaults come from the project plan.
public struct AlertSettings: Equatable, Codable, Sendable {
    public var warmCelsius = 35.0
    public var overheatedCelsius = 40.0
    public var drainPercentPerHour = 25.0
    public var lowChargePercent = 30
    public var chargeLimitPercent = 80
    public var fullHours = 4.0
    public var remindsToUnplugAtLimit = false

    public init() {}

    public func makeRules() -> [any AlertRule] {
        var rules: [any AlertRule] = [
            TemperatureRule.warm(threshold: warmCelsius),
            TemperatureRule.overheated(threshold: overheatedCelsius),
            FastDrainRule(percentPerHour: drainPercentPerHour),
            LowChargeRule(threshold: lowChargePercent),
            FullForTooLongRule(hours: fullHours)
        ]
        if remindsToUnplugAtLimit {
            rules.append(ChargedEnoughRule(limit: chargeLimitPercent))
        }
        return rules
    }
}
