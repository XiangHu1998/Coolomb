import Charts
import CoolombCore
import SwiftUI

struct HistoryChart: View {
    let series: HistorySeries
    @State private var hoveredDate: Date?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            readout
            chart
            Text(caption)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// The hovered value, or the range when nothing is hovered. It stays above the plot, so nothing jumps.
    private var readout: some View {
        VStack(alignment: .leading, spacing: 0) {
            Group {
                if let hovered { Text(hovered.date, format: hoverDateFormat) } else { Text("Range") }
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)
            Text(hovered.map { series.format($0.value, fractionDigits: hoverDigits) } ?? rangeText)
                .font(.title2.weight(.semibold))
        }
        .monospacedDigit()
    }

    private var hoverDigits: Int { series.metric == .charge ? 0 : 1 }

    private var rangeText: String {
        let low = series.format(lowest)
        let high = series.format(highest)
        return low == high ? low : "\(low) – \(high)"
    }

    private var chart: some View {
        Chart {
            guides
            if series.metric == .charge { bars } else { line }
            if let hovered, series.metric != .charge {
                RuleMark(x: .value("Time", hovered.date))
                    .lineStyle(StrokeStyle(lineWidth: 1))
                    .foregroundStyle(Color.primary.opacity(0.25))
            }
        }
        .chartYScale(domain: series.domain)
        // Keeps the first bar inside the plot and the last point clear of the axis labels.
        .chartXScale(range: .plotDimension(startPadding: series.metric == .charge ? 2 : 0, endPadding: 8))
        .chartXAxis {
            AxisMarks(preset: .aligned, values: .automatic(desiredCount: 4)) { _ in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [2, 3])).foregroundStyle(Color.primary.opacity(0.15))
                AxisValueLabel(format: axisDateFormat).font(.caption2)
            }
        }
        .chartYAxis {
            AxisMarks(position: .trailing, values: series.axisValues) { value in
                AxisGridLine().foregroundStyle(Color.primary.opacity(0.08))
                AxisValueLabel {
                    if let number = value.as(Double.self) { Text(axisLabel(number)) }
                }
                .font(.caption2)
            }
        }
        .chartOverlay { proxy in
            GeometryReader { geometry in
                Rectangle().fill(.clear).contentShape(Rectangle())
                    .onContinuousHover { phase in hover(phase, proxy: proxy, geometry: geometry) }
            }
        }
        .frame(height: 104)
        .accessibilityLabel(Text("Low \(series.format(lowest)), high \(series.format(highest))"))
    }

    @ChartContentBuilder
    private var bars: some ChartContent {
        ForEach(series.points) { point in
            BarMark(x: .value("Time", point.date), y: .value("Value", point.value), width: .fixed(3.5))
                .cornerRadius(1.5)
                .foregroundStyle(series.color.opacity(hovered == nil || hovered?.date == point.date ? 1 : 0.35))
        }
    }

    @ChartContentBuilder
    private var line: some ChartContent {
        ForEach(series.points) { point in
            AreaMark(
                x: .value("Time", point.date),
                yStart: .value("Base", series.domain.lowerBound),
                yEnd: .value("Value", point.value),
                series: .value("Segment", point.segment)
            )
            .interpolationMethod(.monotone)
            .foregroundStyle(LinearGradient(
                colors: [series.color.opacity(0.28), series.color.opacity(0.02)],
                startPoint: .top, endPoint: .bottom
            ))
        }
        ForEach(series.points) { point in
            LineMark(
                x: .value("Time", point.date),
                y: .value("Value", point.value),
                series: .value("Segment", "values-\(point.segment)")
            )
            .interpolationMethod(.monotone)
            .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            .foregroundStyle(series.color)
        }
        if let marked = hovered ?? series.points.last {
            PointMark(x: .value("Time", marked.date), y: .value("Value", marked.value))
                .symbolSize(44)
                .foregroundStyle(series.color)
        }
    }

    @ChartContentBuilder
    private var guides: some ChartContent {
        if series.metric == .temperature {
            RuleMark(y: .value("Warm", series.settings.warmCelsius))
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                .foregroundStyle(Palette.warm)
        } else if series.metric == .health {
            ForEach(series.reference) { point in
                LineMark(
                    x: .value("Time", point.date),
                    y: .value("Value", point.value),
                    series: .value("Segment", "reference")
                )
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                // Inside a chart, plain `.primary` means the accent colour.
                .foregroundStyle(Color.primary.opacity(0.5))
            }
        }
    }

    private var caption: LocalizedStringKey {
        switch series.metric {
        case .temperature:
            "Dashed line: warm alert at \(series.format(series.settings.warmCelsius))"
        case .charge:
            "Easiest on the battery: \(DisplayFormat.percent(Double(series.settings.lowChargePercent))) to \(DisplayFormat.percent(Double(series.settings.chargeLimitPercent)))"
        case .health:
            "Dashed line: typical for the cycle count. Estimated from raw capacity, so it can differ slightly from the figure macOS shows."
        }
    }

    private var hovered: HistorySeries.Point? { hoveredDate.flatMap(series.point(nearest:)) }
    private var lowest: Double { series.points.map(\.value).min() ?? 0 }
    private var highest: Double { series.points.map(\.value).max() ?? 0 }

    private var axisDateFormat: Date.FormatStyle {
        // Digits only: "12月20日" does not fit at the end of the axis.
        if series.metric == .health { return .dateTime.month(.defaultDigits).day() }
        return series.range == .day ? .dateTime.hour() : .dateTime.weekday(.abbreviated)
    }

    private var hoverDateFormat: Date.FormatStyle {
        series.metric == .health
            ? .dateTime.year().month(.abbreviated).day()
            : .dateTime.weekday(.abbreviated).hour().minute()
    }

    private func axisLabel(_ value: Double) -> String {
        series.metric == .temperature ? DisplayFormat.number(value) + "°" : DisplayFormat.percent(value)
    }

    private func hover(_ phase: HoverPhase, proxy: ChartProxy, geometry: GeometryProxy) {
        guard case .active(let location) = phase, let plot = proxy.plotFrame else {
            hoveredDate = nil
            return
        }
        hoveredDate = proxy.value(atX: location.x - geometry[plot].minX)
    }
}
