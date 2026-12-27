import CoolombCore
import SwiftUI

enum HistoryPage: Hashable {
    case chart(HistoryMetric)
    case wear

    static let all = HistoryMetric.allCases.map(HistoryPage.chart) + [.wear]

    var name: LocalizedStringKey {
        switch self {
        case .chart(let metric): metric.name
        case .wear: "Wear"
        }
    }
}

struct HistoryView: View {
    let history: BatteryHistory
    let settings: AlertSettings

    @State private var page: HistoryPage
    @State private var range = HistoryRange.day

    init(history: BatteryHistory, settings: AlertSettings, page: HistoryPage = .chart(.temperature)) {
        self.history = history
        self.settings = settings
        _page = State(initialValue: page)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Picker("Chart", selection: $page) {
                ForEach(HistoryPage.all, id: \.self) { Text($0.name) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            switch page {
            case .chart(let metric):
                // Beside the readout, where no language makes the row too wide.
                chart(metric).overlay(alignment: .topTrailing) {
                    if metric != .health { rangePicker }
                }
            case .wear:
                if let report = WearReport(samples: history.samples, endingAt: Date()) {
                    WearReportView(report: report)
                } else {
                    placeholder("Collecting data. The report starts in about 10 minutes.")
                }
            }
        }
    }

    private var rangePicker: some View {
        Picker("Period", selection: $range) {
            ForEach(HistoryRange.allCases, id: \.self) { Text($0.name) }
        }
        .pickerStyle(.menu)
        .labelsHidden()
        .fixedSize()
    }

    private func chart(_ metric: HistoryMetric) -> some View {
        Group {
            let series = HistorySeries(metric: metric, range: range, history: history, settings: settings, now: Date())
            if series.points.count < 2 {
                placeholder(metric == .health
                    ? "Health is recorded once a day. The chart starts tomorrow."
                    : "Collecting data. The chart starts in about 10 minutes.")
            } else {
                HistoryChart(series: series)
                    // A new series starts without the old selection.
                    .id("\(metric)-\(range)")
            }
        }
    }

    private func placeholder(_ message: LocalizedStringKey) -> some View {
        Text(message)
            .font(.callout)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, minHeight: 156)
    }
}
