import CoolombCore
import SwiftUI

struct HistoryView: View {
    let history: BatteryHistory
    let settings: AlertSettings

    @State private var metric: HistoryMetric
    @State private var range = HistoryRange.day

    init(history: BatteryHistory, settings: AlertSettings, metric: HistoryMetric = .temperature) {
        self.history = history
        self.settings = settings
        _metric = State(initialValue: metric)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Picker("Chart", selection: $metric) {
                ForEach(HistoryMetric.allCases, id: \.self) { Text($0.name) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            // Beside the readout, where no language makes the row too wide.
            content.overlay(alignment: .topTrailing) {
                if metric != .health { rangePicker }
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

    private var content: some View {
        Group {
            let series = HistorySeries(metric: metric, range: range, history: history, settings: settings, now: Date())
            if series.points.count < 2 {
                Text(metric == .health
                    ? "Health is recorded once a day. The chart starts tomorrow."
                    : "Collecting data. The chart starts in about 10 minutes.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity, minHeight: 156)
            } else {
                HistoryChart(series: series)
                    // A new series starts without the old selection.
                    .id("\(metric)-\(range)")
            }
        }
    }
}
