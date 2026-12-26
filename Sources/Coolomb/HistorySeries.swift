import CoolombCore
import SwiftUI

enum HistoryMetric: CaseIterable {
    case temperature, charge, health

    var name: LocalizedStringKey {
        switch self {
        case .temperature: "Temperature"
        case .charge: "Charge"
        case .health: "Health"
        }
    }
}

enum HistoryRange: CaseIterable {
    case day, week

    var name: LocalizedStringKey {
        switch self {
        case .day: "24 hours"
        case .week: "7 days"
        }
    }

    /// Charge is drawn as about 48 bars, whatever the range.
    var barInterval: TimeInterval { duration / 48 }

    var duration: TimeInterval {
        switch self {
        case .day: 24 * 3600
        case .week: 7 * 24 * 3600
        }
    }
}

/// Everything one chart needs, worked out before any drawing.
struct HistorySeries {
    struct Point: Identifiable {
        let date: Date
        let value: Double
        /// Changes after a gap, so the line breaks where the Mac slept.
        let segment: Int
        var id: Date { date }
    }

    private static let longestGap: TimeInterval = 30 * 60

    let metric: HistoryMetric
    let range: HistoryRange
    let points: [Point]
    /// The health expected for the cycle count on each date; empty for other metrics.
    let reference: [Point]
    let settings: AlertSettings

    init(metric: HistoryMetric, range: HistoryRange, history: BatteryHistory, settings: AlertSettings, now: Date) {
        self.metric = metric
        self.range = range
        self.settings = settings
        let start = now.addingTimeInterval(-range.duration)
        let samples = history.samples.filter { $0.date >= start }
        switch metric {
        case .temperature:
            points = Self.segmented(samples.map { ($0.date, $0.temperatureCelsius) })
            reference = []
        case .charge:
            points = Self.bars(samples, every: range.barInterval)
            reference = []
        case .health:
            points = history.healthRecords.map { Point(date: $0.date, value: $0.healthPercent, segment: 0) }
            reference = history.healthRecords.map {
                Point(date: $0.date, value: HealthTrend.expectedHealth(atCycle: $0.cycleCount), segment: 0)
            }
        }
    }

    var color: Color {
        switch metric {
        case .temperature:
            Palette.temperature(
                points.last?.value ?? 0, warmAt: settings.warmCelsius, hotAt: settings.overheatedCelsius
            )
        case .charge: Palette.charge
        case .health: Palette.health
        }
    }

    var domain: ClosedRange<Double> {
        let values = points.map(\.value)
        let low = values.min() ?? 0
        let high = values.max() ?? 100
        switch metric {
        case .temperature: return (low - 2).rounded(.down)...max(high + 1, settings.warmCelsius + 1).rounded(.up)
        case .charge: return 0...100
        case .health: return max(0, (low - 3).rounded(.down))...100
        }
    }

    /// Round steps, except for charge: there the axis marks the recommended range.
    var axisValues: [Double] {
        if metric == .charge {
            return [0, Double(settings.lowChargePercent), Double(settings.chargeLimitPercent), 100]
        }
        let span = domain.upperBound - domain.lowerBound
        let step = [1.0, 2, 5, 10, 20].first { span / $0 <= 4 } ?? 25
        let first = (domain.lowerBound / step).rounded(.up) * step
        return Array(stride(from: first, through: domain.upperBound, by: step))
    }

    func format(_ value: Double, fractionDigits: Int = 0) -> String {
        metric == .temperature
            ? DisplayFormat.celsius(value, fractionDigits: fractionDigits)
            : DisplayFormat.percent(value, fractionDigits: fractionDigits)
    }

    func point(nearest date: Date) -> Point? {
        points.min { abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date)) }
    }

    /// The last charge in each slot. Slots the Mac slept through stay empty.
    private static func bars(_ samples: [BatterySample], every interval: TimeInterval) -> [Point] {
        let slots = Dictionary(grouping: samples) { ($0.date.timeIntervalSinceReferenceDate / interval).rounded(.down) }
        return slots.keys.sorted().compactMap { slot in
            guard let last = slots[slot]?.last else { return nil }
            let middle = Date(timeIntervalSinceReferenceDate: (slot + 0.5) * interval)
            return Point(date: middle, value: Double(last.chargePercent), segment: 0)
        }
    }

    private static func segmented(_ values: [(Date, Double)]) -> [Point] {
        var segment = 0
        var previous: Date?
        return values.map { date, value in
            if let previous, date.timeIntervalSince(previous) > longestGap { segment += 1 }
            previous = date
            return Point(date: date, value: value, segment: segment)
        }
    }
}
