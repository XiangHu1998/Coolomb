import AppKit
import CoolombCore
import SwiftUI

struct StatusView: View {
    let model: BatteryModel

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if let alert = model.latestAlert {
                AlertBanner(alert: alert, dismiss: model.dismissAlert)
            }
            if let message = model.errorMessage {
                Label(message, systemImage: "exclamationmark.circle.fill")
                    .foregroundStyle(Palette.hot)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let reading = model.reading {
                cell(reading)
                ReadingsRow(reading: reading, temperatureColor: temperatureColor(reading))
                HistoryView(history: model.history, settings: model.settings)
            }
            Divider()
            footer
        }
        .padding(18)
        .frame(width: 360)
    }

    private func cell(_ reading: BatteryReading) -> some View {
        let capacity = model.systemHealth.map { Double($0.maximumCapacityPercent) } ?? reading.healthPercent
        let expected = HealthTrend.expectedHealth(atCycle: reading.cycleCount)
        return VStack(alignment: .leading, spacing: 8) {
            CellView(
                chargePercent: reading.chargePercent,
                maximumCapacityPercent: capacity,
                isCharging: reading.isCharging,
                color: temperatureColor(reading)
            )
            HStack(alignment: .firstTextBaseline) {
                Text(stateDescription(reading))
                Spacer()
                Text("Maximum capacity \(DisplayFormat.percent(capacity))").fontWeight(.medium)
            }
            Text("About \(DisplayFormat.percent(expected)) is typical after \(DisplayFormat.number(Double(reading.cycleCount))) cycles")
                .font(.caption)
                .foregroundStyle(.secondary)
                .help(Text("A rough guide, based on Apple’s design target of \(DisplayFormat.percent(80)) after \(DisplayFormat.number(1000)) cycles."))
        }
    }

    private func temperatureColor(_ reading: BatteryReading) -> Color {
        Palette.temperature(
            reading.temperatureCelsius,
            warmAt: model.settings.warmCelsius,
            hotAt: model.settings.overheatedCelsius
        )
    }

    private func stateDescription(_ reading: BatteryReading) -> LocalizedStringKey {
        if reading.isCharging { return "Charging" }
        return reading.isPluggedIn ? "Plugged in, not charging" : "On battery"
    }

    private var footer: some View {
        HStack(spacing: 14) {
            Button("Charge Limit…", action: openBatterySettings)
                .help(Text("Opens Battery settings"))
            Spacer()
            if let until = model.snoozedUntil, until > Date() {
                Image(systemName: "bell.slash.fill")
                    .foregroundStyle(.secondary)
                    .help(Text("Alerts are paused until tomorrow"))
                    .accessibilityLabel(Text("Alerts are paused until tomorrow"))
            } else {
                iconButton("bell", "Pause alerts until tomorrow", action: model.snoozeUntilTomorrow)
            }
            SettingsLink { Image(systemName: "gearshape") }
                .buttonStyle(.borderless)
                .help(Text("Settings"))
                .accessibilityLabel(Text("Settings"))
                // A menu bar app is not active, so its window would open behind the others.
                .simultaneousGesture(TapGesture().onEnded { NSApp.activate(ignoringOtherApps: true) })
            iconButton("power", "Quit Coolomb") { NSApp.terminate(nil) }
        }
        .imageScale(.large)
    }

    private func iconButton(_ symbol: String, _ name: LocalizedStringKey, action: @escaping () -> Void) -> some View {
        Button(action: action) { Image(systemName: symbol) }
            .buttonStyle(.borderless)
            .help(Text(name))
            .accessibilityLabel(Text(name))
    }

    private func openBatterySettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.Battery-Settings.extension") else { return }
        NSWorkspace.shared.open(url)
    }
}

private struct ReadingsRow: View {
    let reading: BatteryReading
    let temperatureColor: Color

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            value(DisplayFormat.celsius(reading.temperatureCelsius), "Temperature", "thermometer.medium", temperatureColor)
            value(DisplayFormat.number(abs(reading.powerWatts), fractionDigits: 1) + " W", "Power", "bolt", .secondary)
            value(DisplayFormat.number(Double(reading.cycleCount)), "Cycles", "arrow.triangle.2.circlepath", .secondary)
        }
    }

    private func value(_ text: String, _ name: LocalizedStringKey, _ symbol: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(text)
                .font(.system(.title3, design: .rounded, weight: .semibold))
                .monospacedDigit()
            Label { Text(name).foregroundStyle(.secondary) } icon: { Image(systemName: symbol).foregroundStyle(color) }
                .font(.caption)
                .labelStyle(.titleAndIcon)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

private struct AlertBanner: View {
    let alert: BatteryAlert
    let dismiss: () -> Void

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(color)
            VStack(alignment: .leading, spacing: 3) {
                Text(alert.title).fontWeight(.semibold)
                Text(alert.message).font(.callout).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            Button(action: dismiss) { Image(systemName: "xmark") }
                .buttonStyle(.borderless)
                .help(Text("Dismiss"))
                .accessibilityLabel(Text("Dismiss"))
        }
        .padding(12)
        .background(color.opacity(0.13), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private var color: Color { alert.kind == .overheated ? Palette.hot : Palette.warm }
}
