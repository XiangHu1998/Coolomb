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
        HStack(alignment: .firstTextBaseline) {
            if let hovered {
                Text(series.format(hovered.value, fractionDigits: 1)).fontWeight(.semibold)
                Text(hovered.date, format: hoverDateFormat).foregroundStyle(.secondary)
            } else {
                Text("Low \(series.format(lowest)), high \(series.format(highest))").foregroundStyle(.secondary)
            }
        }
        .font(.callout)
        .monospacedDigit()
    }

    private var chart: some View {
        Chart {
            guides
            ForEach(series.points) { point in
                AreaMark(
                    x: .value("Time", point.date),
                    yStart: .value("Base", series.domain.lowerBound),
                    yEnd: .value("Value", point.value),
                    series: .value("Segment", point.segment)
                )
                .interpolationMethod(.monotone)
                .foregroundStyle(LinearGradient(
                    colors: [series.color.opacity(0.30), series.color.opacity(0.02)],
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
            if let hovered {
                RuleMark(x: .value("Time", hovered.date))
                    .lineStyle(StrokeStyle(lineWidth: 1))
                    .foregroundStyle(Color.primary.opacity(0.25))
            }
        }
        .chartYScale(domain: series.domain)
        // Keeps the last point clear of the axis labels.
        .chartXScale(range: .plotDimension(endPadding: 8))
        .chartXAxis {
            AxisMarks(preset: .aligned, values: .automatic(desiredCount: 4)) { _ in
                AxisValueLabel(format: axisDateFormat).font(.caption2)
            }
        }
        .chartYAxis {
            AxisMarks(position: .trailing, values: .automatic(desiredCount: 4)) { value in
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
        .frame(height: 124)
        .accessibilityLabel(Text("Low \(series.format(lowest)), high \(series.format(highest))"))
    }

    @ChartContentBuilder
    private var guides: some ChartContent {
        switch series.metric {
        case .temperature:
            RuleMark(y: .value("Warm", series.settings.warmCelsius))
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                .foregroundStyle(Palette.warm)
        case .charge:
            RectangleMark(
                yStart: .value("From", series.settings.lowChargePercent),
                yEnd: .value("To", series.settings.chargeLimitPercent)
            )
            .foregroundStyle(Palette.cool.opacity(0.10))
        case .health:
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
            "Shaded: gentlest range, \(DisplayFormat.percent(Double(series.settings.lowChargePercent))) to \(DisplayFormat.percent(Double(series.settings.chargeLimitPercent)))"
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
