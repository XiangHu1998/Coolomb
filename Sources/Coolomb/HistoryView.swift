import Charts
import CoolombCore
import SwiftUI

struct HistoryView: View {
    private enum Metric: String, CaseIterable {
        case temperature = "温度"
        case charge = "电量"
        case health = "健康度"
    }

    let history: BatteryHistory
    @State private var metric = Metric.temperature

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Picker("曲线", selection: $metric) {
                ForEach(Metric.allCases, id: \.self) { Text($0.rawValue) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            if points.count < 2 {
                Text(metric == .health ? "健康度每天记录一次，明天开始显示曲线。" : "正在收集数据，约 10 分钟后显示曲线。")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 110)
            } else {
                Chart(points, id: \.date) { point in
                    LineMark(x: .value("时间", point.date), y: .value(metric.rawValue, point.value))
                }
                .chartYScale(domain: .automatic(includesZero: false))
                .frame(height: 110)
                .accessibilityLabel("\(metric.rawValue)曲线")
            }
            if metric == .health {
                Text("由原始容量估算，与系统显示的最大容量略有差异。").font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private var points: [(date: Date, value: Double)] {
        let dayAgo = Date().addingTimeInterval(-24 * 3600)
        let recent = history.samples.filter { $0.date >= dayAgo }
        switch metric {
        case .temperature: return recent.map { ($0.date, $0.temperatureCelsius) }
        case .charge: return recent.map { ($0.date, Double($0.chargePercent)) }
        case .health: return history.healthRecords.map { ($0.date, $0.healthPercent) }
        }
    }
}
