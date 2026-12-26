import AppKit
import CoolombCore
import SwiftUI

struct StatusView: View {
    let model: BatteryModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let alert = model.latestAlert {
                AlertBanner(alert: alert, dismiss: model.dismissAlert)
            }
            if let message = model.errorMessage {
                Label(message, systemImage: "exclamationmark.circle").foregroundStyle(.red)
            }
            if let reading = model.reading {
                header(reading)
                Divider()
                facts(reading)
                Divider()
                HistoryView(history: model.history)
            }
            Divider()
            footer
        }
        .padding(16)
        .frame(width: 340)
    }

    private func header(_ reading: BatteryReading) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text("\(reading.chargePercent)%").font(.system(size: 34, weight: .semibold, design: .rounded))
            VStack(alignment: .leading) {
                Text(stateDescription(reading))
                Text(String(format: "%.1f W", abs(reading.powerWatts))).foregroundStyle(.secondary)
            }
            Spacer()
            Label(String(format: "%.1f°C", reading.temperatureCelsius), systemImage: "thermometer.medium")
                .foregroundStyle(reading.temperatureCelsius >= model.settings.warmCelsius ? .red : .primary)
        }
        .monospacedDigit()
    }

    private func facts(_ reading: BatteryReading) -> some View {
        Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 6) {
            if let health = model.systemHealth {
                fact("最大容量", "\(health.maximumCapacityPercent)%")
            }
            fact("循环次数", "\(reading.cycleCount)")
            fact("按循环估算", String(format: "约 %.0f%%", HealthTrend.expectedHealth(atCycle: reading.cycleCount)))
                .help("按 1000 次循环后剩 80% 折算，只作参考")
        }
        .monospacedDigit()
    }

    private func fact(_ name: String, _ value: String) -> some View {
        GridRow {
            Text(name).foregroundStyle(.secondary)
            Text(value).gridColumnAlignment(.trailing).frame(maxWidth: .infinity, alignment: .trailing)
        }
    }

    private var footer: some View {
        HStack {
            Button("充电上限…", action: openBatterySettings).help("打开系统的电池设置")
            if let until = model.snoozedUntil, until > Date() {
                Text("提醒已暂停到明天").foregroundStyle(.secondary)
            } else {
                Button("今天不再提醒", action: model.snoozeUntilTomorrow)
            }
            Spacer()
            SettingsLink { Image(systemName: "gearshape") }.accessibilityLabel("设置")
            Button { NSApplication.shared.terminate(nil) } label: { Image(systemName: "power") }
                .accessibilityLabel("退出 Coolomb")
        }
    }

    private func stateDescription(_ reading: BatteryReading) -> String {
        if reading.isCharging { return "正在充电" }
        return reading.isPluggedIn ? "已接电源，未充电" : "使用电池"
    }

    private func openBatterySettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.Battery-Settings.extension") else { return }
        NSWorkspace.shared.open(url)
    }
}

private struct AlertBanner: View {
    let alert: BatteryAlert
    let dismiss: () -> Void

    var body: some View {
        HStack(alignment: .top) {
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 2) {
                Text(alert.title).fontWeight(.semibold)
                Text(alert.message).fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            Button(action: dismiss) { Image(systemName: "xmark") }
                .buttonStyle(.borderless)
                .accessibilityLabel("关闭提醒")
        }
        .padding(10)
        .background(.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
    }
}
