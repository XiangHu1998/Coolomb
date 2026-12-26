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
            points = Self.segmented(samples.map { ($0.date, Double($0.chargePercent)) })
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
        case .charge: Palette.cool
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

    func format(_ value: Double, fractionDigits: Int = 0) -> String {
        metric == .temperature
            ? DisplayFormat.celsius(value, fractionDigits: fractionDigits)
            : DisplayFormat.percent(value, fractionDigits: fractionDigits)
    }

    func point(nearest date: Date) -> Point? {
        points.min { abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date)) }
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
