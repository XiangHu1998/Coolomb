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

    public mutating func process(_ reading: BatteryReading, healthAlert: BatteryAlert? = nil) -> [BatteryAlert] {
        var alerts: [BatteryAlert] = []
        // Every rule sees every reading, even while snoozed, so its clock stays right.
        for index in rules.indices {
            if let alert = rules[index].evaluate(reading) {
                alerts.append(alert)
            }
        }
        if let healthAlert {
            alerts.append(healthAlert)
        }
        if alerts.contains(where: { $0.kind == .overheated }) {
            alerts.removeAll { $0.kind == .warm }
        }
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
    /// Ageing cannot be undone in an afternoon, so it is worth at most one reminder a week.
    var cooldown: TimeInterval {
        self == .fastAging ? 7 * 24 * 3600 : 2 * 3600
    }
}
