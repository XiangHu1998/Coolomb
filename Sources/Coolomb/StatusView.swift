import AppKit
import CoolombCore
import CoolombSystem
import SwiftUI

/// Grouped like Control Centre and System Settings: a title, inset groups, then menu commands.
struct StatusView: View {
    let model: BatteryModel
    @Environment(\.openSettings) private var openSettings
    /// Closes the menu window, as choosing a command closes a menu.
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let reading = model.reading { title(reading).padding(.horizontal, 6) }
            if let alert = model.latestAlert { AlertGroup(alert: alert, dismiss: model.dismissAlert) }
            if let message = model.errorMessage { ErrorText(message).padding(.horizontal, 6) }
            if model.needsLessLoad { EnergyView(model: model.energy) }
            ChargeLimitGroup(model: model, openBatterySettings: openBatterySettings)
            if let reading = model.reading {
                // The list has moved up, in place of figures that do not help cool the Mac.
                if !model.needsLessLoad {
                    details(reading)
                    EnergyView(model: model.energy)
                }
                HistoryView(history: model.history, settings: model.settings).grouped()
            }
            Divider().padding(.horizontal, 6)
            commands
        }
        .padding(12)
        .frame(width: 344)
        .taskWhileVisible { await model.refreshChargeLimit() }
        .taskWhileVisible { await model.followEnergy() }
    }

    private func title(_ reading: BatteryReading) -> some View {
        HStack(alignment: .center, spacing: 10) {
            BatteryIconView(reading: reading)
            VStack(alignment: .leading, spacing: 1) {
                Text("Battery").font(.headline)
                Text(reading.powerState.name).font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer()
            Text(DisplayFormat.percent(Double(reading.chargePercent)))
                .font(.title.weight(.semibold))
                .monospacedDigit()
        }
    }

    private func details(_ reading: BatteryReading) -> some View {
        let cycles = DisplayFormat.number(Double(reading.cycleCount))
        let expected = DisplayFormat.percent(HealthTrend.expectedHealth(atCycle: reading.cycleCount))
        return GroupedRows {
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
            CommandRow("Settings…") {
                dismiss()
                // A menu bar app is not active, so its window would open behind the others.
                NSApp.activate(ignoringOtherApps: true)
                openSettings()
            }
            CommandRow("Quit Coolomb") { NSApp.terminate(nil) }
        }
    }

    private func openBatterySettings() {
        dismiss()
        guard let url = URL(string: "x-apple.systempreferences:com.apple.Battery-Settings.extension") else { return }
        NSWorkspace.shared.open(url)
    }
}

extension PowerState {
    var name: LocalizedStringKey {
        switch self {
        case .onBattery: "On battery"
        case .charging: "Charging"
        case .pluggedIn: "Plugged in, not charging"
        }
    }
}

private struct ChargeLimitGroup: View {
    let model: BatteryModel
    let openBatterySettings: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Charge Limit")
            if let limit = model.chargeLimit {
                Picker("Charge Limit", selection: Binding(get: { limit.current }, set: model.setChargeLimit)) {
                    ForEach(limit.options, id: \.self) { Text(DisplayFormat.percent(Double($0))) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .disabled(model.isChangingChargeLimit)
                .help(Text("macOS stops charging near this level. It may still charge fully now and then to keep its readings accurate."))
                fullChargeControl(limit)
                if let message = model.chargeLimitError { ErrorText(message) }
            } else {
                Button("Set Charge Limit in Battery Settings…", action: openBatterySettings)
            }
        }
        .grouped()
    }

    @ViewBuilder
    private func fullChargeControl(_ limit: ChargeLimitState) -> some View {
        if let fullCharge = model.fullCharge {
            HStack(alignment: .firstTextBaseline) {
                Text("Charging to full once. The limit returns to \(DisplayFormat.percent(Double(fullCharge.previousLimit))) after you unplug.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                Button("Cancel", action: model.endFullCharge)
            }
            .controlSize(.small)
            .disabled(model.isChangingChargeLimit)
        } else if limit.current < ChargeLimitState.noLimit {
            Button("Charge to Full Once", action: model.chargeToFullOnce)
                .controlSize(.small)
                .disabled(model.isChangingChargeLimit)
                .help(Text("For a day away from a socket. The limit returns to \(DisplayFormat.percent(Double(limit.current))) after you unplug."))
        }
    }
}

/// Rows in one group with a hairline between them.
private struct GroupedRows: View {
    private let rows: [AnyView]

    init(@RowsBuilder rows: () -> [AnyView]) {
        self.rows = rows()
    }

    var body: some View {
        VStack(spacing: 5) {
            ForEach(rows.indices, id: \.self) { index in
                if index > 0 { Divider().opacity(0.6) }
                rows[index]
            }
        }
        .grouped()
    }

    @resultBuilder
    enum RowsBuilder {
        static func buildExpression(_ row: some View) -> [AnyView] { [AnyView(row)] }
        static func buildBlock(_ rows: [AnyView]...) -> [AnyView] { rows.flatMap { $0 } }
        static func buildOptional(_ rows: [AnyView]?) -> [AnyView] { rows ?? [] }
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
                .padding(.horizontal, 6)
                .padding(.vertical, 4)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .background(
            Color.primary.opacity(isHovered && isEnabled ? 0.10 : 0),
            in: RoundedRectangle(cornerRadius: 6, style: .continuous)
        )
        .onHover { isHovered = $0 }
    }
}

private struct AlertGroup: View {
    let alert: BatteryAlert
    let dismiss: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            GlyphView(glyph: Glyph(alert.kind), size: 20).foregroundStyle(color)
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
        .grouped(tint: color, opacity: 0.14)
    }

    private var color: Color { alert.kind == .overheated ? Palette.hot : Palette.warm }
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
