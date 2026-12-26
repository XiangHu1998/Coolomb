import AppKit
import CoolombCore
import CoolombSystem
import SwiftUI

/// Laid out like the battery menu that comes with macOS: a title line, plain rows, then commands.
struct StatusView: View {
    let model: BatteryModel
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Group {
                if let reading = model.reading { title(reading) }
                if let alert = model.latestAlert {
                    AlertRow(alert: alert, dismiss: model.dismissAlert).padding(.top, 10)
                }
                if let message = model.errorMessage { ErrorText(message).padding(.top, 8) }
            }
            .padding(.horizontal, Self.inset)

            separator
            ChargeLimitSection(model: model, openBatterySettings: openBatterySettings)

            if let reading = model.reading {
                separator
                details(reading).padding(.horizontal, Self.inset)
                separator
                HistoryView(history: model.history, settings: model.settings).padding(.horizontal, Self.inset)
            }
            separator
            commands
        }
        .padding(.vertical, 12)
        .frame(width: 320)
        .task { await model.refreshChargeLimit() }
    }

    fileprivate static let inset: CGFloat = 14

    private var separator: some View {
        Divider().padding(.horizontal, Self.inset).padding(.vertical, 8)
    }

    private func title(_ reading: BatteryReading) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text("Battery").fontWeight(.semibold)
                Spacer()
                Text(DisplayFormat.percent(Double(reading.chargePercent))).foregroundStyle(.secondary).monospacedDigit()
            }
            Text(powerSource(reading)).font(.subheadline).foregroundStyle(.secondary)
        }
    }

    private func powerSource(_ reading: BatteryReading) -> LocalizedStringKey {
        if reading.isCharging { return "Power source: power adapter, charging" }
        return reading.isPluggedIn ? "Power source: power adapter" : "Power source: battery"
    }

    private func details(_ reading: BatteryReading) -> some View {
        let cycles = DisplayFormat.number(Double(reading.cycleCount))
        let expected = DisplayFormat.percent(HealthTrend.expectedHealth(atCycle: reading.cycleCount))
        return VStack(spacing: 5) {
            DetailRow("Temperature", DisplayFormat.celsius(reading.temperatureCelsius), color: temperatureColor(reading))
            DetailRow("Power", DisplayFormat.number(abs(reading.powerWatts), fractionDigits: 1) + " W")
            DetailRow("Full charge now", milliampHours(reading.capacityMilliampHours))
            DetailRow("Full charge when new", milliampHours(reading.designCapacityMilliampHours))
            if let health = model.systemHealth {
                DetailRow("Maximum capacity", DisplayFormat.percent(Double(health.maximumCapacityPercent)))
                    .help(Text("About \(expected) is typical after \(cycles) cycles."))
            }
            DetailRow("Cycle count", cycles)
        }
    }

    private func milliampHours(_ value: Int) -> String {
        String(localized: "\(DisplayFormat.number(Double(value))) mAh")
    }

    private func temperatureColor(_ reading: BatteryReading) -> Color {
        guard reading.temperatureCelsius >= model.settings.warmCelsius else { return .secondary }
        return Palette.temperature(
            reading.temperatureCelsius,
            warmAt: model.settings.warmCelsius,
            hotAt: model.settings.overheatedCelsius
        )
    }

    private var commands: some View {
        VStack(spacing: 0) {
            if let until = model.snoozedUntil, until > Date() {
                CommandRow("Alerts Paused Until Tomorrow") {}.disabled(true)
            } else {
                CommandRow("Pause Alerts Until Tomorrow", action: model.snoozeUntilTomorrow)
            }
            CommandRow("Battery Settings…", action: openBatterySettings)
            CommandRow("Coolomb Settings…") {
                // A menu bar app is not active, so its window would open behind the others.
                NSApp.activate(ignoringOtherApps: true)
                openSettings()
            }
            CommandRow("Quit Coolomb") { NSApp.terminate(nil) }
        }
    }

    private func openBatterySettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.Battery-Settings.extension") else { return }
        NSWorkspace.shared.open(url)
    }
}

private struct ChargeLimitSection: View {
    let model: BatteryModel
    let openBatterySettings: () -> Void

    var body: some View {
        if let limit = model.chargeLimit {
            VStack(alignment: .leading, spacing: 6) {
                Text("Charge Limit").font(.subheadline).fontWeight(.semibold).foregroundStyle(.secondary)
                Picker("Charge Limit", selection: Binding(get: { limit.current }, set: model.setChargeLimit)) {
                    ForEach(limit.options, id: \.self) { Text(DisplayFormat.percent(Double($0))) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .disabled(model.isChangingChargeLimit)
                .help(Text("macOS stops charging near this level. It may still charge fully now and then to keep its readings accurate."))
                if let message = model.chargeLimitError { ErrorText(message) }
            }
            .padding(.horizontal, StatusView.inset)
        } else {
            CommandRow("Set Charge Limit in Battery Settings…", action: openBatterySettings)
        }
    }
}

private struct DetailRow: View {
    let name: LocalizedStringKey
    let value: String
    let color: Color

    init(_ name: LocalizedStringKey, _ value: String, color: Color = .secondary) {
        self.name = name
        self.value = value
        self.color = color
    }

    var body: some View {
        HStack {
            Text(name)
            Spacer()
            Text(value).foregroundStyle(color).monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }
}

/// A command that highlights under the pointer, as in a system menu.
private struct CommandRow: View {
    let name: LocalizedStringKey
    let action: () -> Void
    @State private var isHovered = false
    @Environment(\.isEnabled) private var isEnabled

    init(_ name: LocalizedStringKey, action: @escaping () -> Void) {
        self.name = name
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Text(name)
                .foregroundStyle(isEnabled ? .primary : .secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .background(
            Color.primary.opacity(isHovered && isEnabled ? 0.10 : 0),
            in: RoundedRectangle(cornerRadius: 6, style: .continuous)
        )
        .padding(.horizontal, 5)
        .onHover { isHovered = $0 }
    }
}

private struct AlertRow: View {
    let alert: BatteryAlert
    let dismiss: () -> Void

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(alert.kind == .overheated ? Palette.hot : Palette.warm)
            VStack(alignment: .leading, spacing: 2) {
                Text(alert.title).fontWeight(.semibold)
                Text(alert.message)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            Button(action: dismiss) { Image(systemName: "xmark.circle.fill") }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .help(Text("Dismiss"))
                .accessibilityLabel(Text("Dismiss"))
        }
    }
}

private struct ErrorText: View {
    let message: String

    init(_ message: String) { self.message = message }

    var body: some View {
        Text(message)
            .font(.subheadline)
            .foregroundStyle(Palette.hot)
            .fixedSize(horizontal: false, vertical: true)
    }
}
