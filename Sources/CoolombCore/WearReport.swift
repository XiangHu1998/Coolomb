import Foundation

/// How much of the last seven days the battery spent warm or highly charged, the two conditions that wear it most.
/// Only time with readings counts, so hours asleep are left out rather than guessed.
public struct WearReport: Equatable, Sendable {
    public enum MainFactor: Sendable {
        case heat, highCharge, neither
    }

    /// Battery University calls anything above 30°C elevated for a lithium-ion battery.
    public static let warmCelsius = 30.0
    public static let highChargePercent = 80
    /// Charge above this counts as high. A Mac held at a limit of 80% can rest a point or so above it; that does not.
    public static let highChargeThreshold = highChargePercent + 2

    private static let period: TimeInterval = 7 * 24 * 3600
    private static let longestGap: TimeInterval = 30 * 60
    private static let smallShare = 0.1
    private static let leastTimeForSummary: TimeInterval = 10 * 3600

    public let recordedTime: TimeInterval
    public let warmTime: TimeInterval
    public let highChargeTime: TimeInterval
    /// Whether there are enough readings, over enough days, to sum up a week.
    public let coversAWeek: Bool

    /// Nil until there are two readings close enough to measure time between them.
    public init?(samples: [BatterySample], endingAt end: Date) {
        let start = end.addingTimeInterval(-Self.period)
        let recent = samples.filter { $0.date >= start && $0.date <= end }
        var recorded = 0.0, warm = 0.0, highCharge = 0.0
        for (sample, next) in zip(recent, recent.dropFirst()) {
            let elapsed = next.date.timeIntervalSince(sample.date)
            guard elapsed <= Self.longestGap else { continue }
            recorded += elapsed
            if sample.temperatureCelsius >= Self.warmCelsius { warm += elapsed }
            if Self.isHighCharge(sample.chargePercent) { highCharge += elapsed }
        }
        guard recorded > 0, let first = recent.first else { return nil }
        recordedTime = recorded
        warmTime = warm
        highChargeTime = highCharge
        coversAWeek = first.date.timeIntervalSince(start) <= 24 * 3600 && recorded >= Self.leastTimeForSummary
    }

    static func isHighCharge(_ percent: Int) -> Bool {
        percent > highChargeThreshold
    }

    public var warmShare: Double { warmTime / recordedTime }
    public var highChargeShare: Double { highChargeTime / recordedTime }

    /// A rough guide: whichever took more of the time.
    public var mainFactor: MainFactor {
        guard max(warmShare, highChargeShare) >= Self.smallShare else { return .neither }
        return warmShare >= highChargeShare ? .heat : .highCharge
    }

    public var advice: String {
        switch mainFactor {
        case .heat:
            String(localized: "Heat was the main strain. A cooler spot and a lighter load help most.")
        case .highCharge:
            String(localized: "High charge was the main strain. A charge limit of \(DisplayFormat.percent(Double(Self.highChargePercent))) helps most.")
        case .neither:
            String(localized: "Little time was spent warm or highly charged. Keep it up.")
        }
    }

    /// The weekly notification, or nil until a whole week is covered.
    public var summary: BatteryAlert? {
        guard coversAWeek else { return nil }
        let warm = DisplayFormat.percent(warmShare * 100)
        let limit = DisplayFormat.celsius(Self.warmCelsius, fractionDigits: 0)
        let high = DisplayFormat.percent(highChargeShare * 100)
        let charge = DisplayFormat.percent(Double(Self.highChargeThreshold))
        let times = String(localized: "At \(limit) or warmer: \(warm) of the time. Above \(charge) charge: \(high).")
        return BatteryAlert(
            kind: .weeklyReport,
            title: String(localized: "Your battery's week"),
            message: "\(times) \(advice)"
        )
    }
}
