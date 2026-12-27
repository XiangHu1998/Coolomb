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

    public var warnsAboutHeatAtHighCharge = true

    public init() {}

    /// Values missing from settings saved by an older version keep their defaults.
    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        func saved<Value: Decodable>(_ key: CodingKeys, or standard: Value) throws -> Value {
            try values.decodeIfPresent(Value.self, forKey: key) ?? standard
        }
        warmCelsius = try saved(.warmCelsius, or: warmCelsius)
        overheatedCelsius = try saved(.overheatedCelsius, or: overheatedCelsius)
        drainPercentPerHour = try saved(.drainPercentPerHour, or: drainPercentPerHour)
        lowChargePercent = try saved(.lowChargePercent, or: lowChargePercent)
        chargeLimitPercent = try saved(.chargeLimitPercent, or: chargeLimitPercent)
        fullHours = try saved(.fullHours, or: fullHours)
        remindsToUnplugAtLimit = try saved(.remindsToUnplugAtLimit, or: remindsToUnplugAtLimit)
        warnsAboutHeatAtHighCharge = try saved(.warnsAboutHeatAtHighCharge, or: warnsAboutHeatAtHighCharge)
    }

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
        if warnsAboutHeatAtHighCharge {
            rules.append(HighChargeHeatRule())
        }
        return rules
    }
}
