import Foundation

public struct BatteryAlert: Equatable, Sendable {
    public enum Kind: String, CaseIterable, Codable, Sendable {
        case warm
        case overheated
        case fastDrain
        case fastAging
        case lowCharge
        case chargedEnough
        case fullForTooLong
        case highChargeHeat
        case weeklyReport
    }

    public let kind: Kind
    public let title: String
    public let message: String

    public init(kind: Kind, title: String, message: String) {
        self.kind = kind
        self.title = title
        self.message = message
    }
}

/// A rule remembers what it needs between readings and reports when its condition holds.
public protocol AlertRule {
    mutating func evaluate(_ reading: BatteryReading) -> BatteryAlert?
}
