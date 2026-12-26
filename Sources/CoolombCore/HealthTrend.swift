import Foundation

public struct HealthRecord: Equatable, Codable, Sendable {
    public let date: Date
    public let healthPercent: Double
    public let cycleCount: Int

    public init(date: Date, healthPercent: Double, cycleCount: Int) {
        self.date = date
        self.healthPercent = healthPercent
        self.cycleCount = cycleCount
    }
}

/// Judges ageing from one health record a day. Medians absorb day-to-day noise.
public struct HealthTrend {
    private static let recordsPerMedian = 7
    private static let comparisonPeriod: TimeInterval = 30 * 24 * 3600
    private static let monthlyDropLimit = 2.0
    private static let referenceGapLimit = 5.0
    /// Apple designs for up to 80% capacity at 1000 cycles: 0.02 points a cycle.
    private static let expectedDropPerCycle = 0.02

    private let records: [HealthRecord]

    public init(records: [HealthRecord]) {
        self.records = records.sorted { $0.date < $1.date }
    }

    public static func expectedHealth(atCycle cycleCount: Int) -> Double {
        max(0, 100 - Double(cycleCount) * expectedDropPerCycle)
    }

    /// Points lost over the last 30 days, or nil until there is enough history.
    public var monthlyDrop: Double? {
        guard let latest = records.last else { return nil }
        let cutoff = latest.date.addingTimeInterval(-Self.comparisonPeriod)
        let earlier = records.filter { $0.date <= cutoff }.suffix(Self.recordsPerMedian)
        guard earlier.count == Self.recordsPerMedian, let now = currentHealth else { return nil }
        return Self.median(earlier.map(\.healthPercent)) - now
    }

    /// Points below what the cycle count suggests, or nil until there is enough history.
    public var gapBelowReference: Double? {
        guard let latest = records.last, let now = currentHealth else { return nil }
        return Self.expectedHealth(atCycle: latest.cycleCount) - now
    }

    public var alert: BatteryAlert? {
        if let monthlyDrop, monthlyDrop >= Self.monthlyDropLimit {
            return Self.alert(String(localized: "Health fell by \(DisplayFormat.number(monthlyDrop, fractionDigits: 1)) points in the last 30 days. Heat and long periods at full charge are common causes. If it keeps falling, contact Apple."))
        }
        if let gapBelowReference, gapBelowReference >= Self.referenceGapLimit {
            return Self.alert(String(localized: "Health is \(DisplayFormat.number(gapBelowReference, fractionDigits: 1)) points lower than expected for its cycle count. Heat and long periods at full charge are common causes. If it keeps falling, contact Apple."))
        }
        return nil
    }

    private var currentHealth: Double? {
        let recent = records.suffix(Self.recordsPerMedian)
        guard recent.count == Self.recordsPerMedian else { return nil }
        return Self.median(recent.map(\.healthPercent))
    }

    private static func alert(_ message: String) -> BatteryAlert {
        BatteryAlert(
            kind: .fastAging,
            title: String(localized: "Health is dropping fast"),
            message: message
        )
    }

    private static func median(_ values: [Double]) -> Double {
        let sorted = values.sorted()
        let middle = sorted.count / 2
        guard sorted.count.isMultiple(of: 2) else { return sorted[middle] }
        return (sorted[middle - 1] + sorted[middle]) / 2
    }
}
