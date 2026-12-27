import Foundation

/// What must outlive a restart, so that quitting the app does not bring alerts back early.
public struct AlertMemory: Equatable, Codable, Sendable {
    public fileprivate(set) var lastDelivered: [String: Date] = [:]
    public fileprivate(set) var snoozedUntil: Date?

    public init() {}
}

/// Runs every rule and decides which alerts are worth interrupting the person for.
public struct AlertMonitor {
    private var rules: [any AlertRule]
    public private(set) var memory: AlertMemory
    /// What held at the last reading, delivered or not.
    public private(set) var active: Set<BatteryAlert.Kind> = []

    public init(rules: [any AlertRule], memory: AlertMemory = AlertMemory()) {
        self.rules = rules
        self.memory = memory
    }

    public mutating func replaceRules(_ rules: [any AlertRule]) {
        self.rules = rules
    }

    public mutating func snooze(until date: Date) {
        memory.snoozedUntil = date
    }

    /// - Parameters:
    ///   - others: alerts worked out from the history rather than from this reading.
    ///   - muted: kinds the person has no use for right now.
    public mutating func process(
        _ reading: BatteryReading,
        others: [BatteryAlert] = [],
        muted: Set<BatteryAlert.Kind> = []
    ) -> [BatteryAlert] {
        var alerts: [BatteryAlert] = []
        // Every rule sees every reading, even while snoozed, so its clock stays right.
        for index in rules.indices {
            if let alert = rules[index].evaluate(reading) {
                alerts.append(alert)
            }
        }
        alerts += others
        active = Set(alerts.map(\.kind))
        if alerts.contains(where: { $0.kind == .overheated }) {
            alerts.removeAll { $0.kind == .warm }
        }
        if alerts.contains(where: { $0.kind == .overheated || $0.kind == .warm }) {
            alerts.removeAll { $0.kind == .highChargeHeat }
        }
        alerts.removeAll { muted.contains($0.kind) }
        return alerts.filter { deliver($0, at: reading.date) }
    }

    private mutating func deliver(_ alert: BatteryAlert, at date: Date) -> Bool {
        if let snoozedUntil = memory.snoozedUntil, date < snoozedUntil { return false }
        if let last = memory.lastDelivered[alert.kind.rawValue], date.timeIntervalSince(last) < alert.kind.cooldown { return false }
        memory.lastDelivered[alert.kind.rawValue] = date
        return true
    }
}

private extension BatteryAlert.Kind {
    var cooldown: TimeInterval {
        switch self {
        // Ageing cannot be undone in an afternoon.
        case .fastAging, .weeklyReport: 7 * 24 * 3600
        // Slow wear, and often a choice: worth one reminder a day.
        case .fullForTooLong, .highChargeHeat: 24 * 3600
        case .warm, .overheated, .fastDrain, .lowCharge, .chargedEnough: 2 * 3600
        }
    }
}
