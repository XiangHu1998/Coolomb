import CoolombCore
import ServiceManagement
import SwiftUI

/// Laid out like a page of System Settings.
struct SettingsView: View {
    @Bindable var model: BatteryModel
    @State private var opensAtLogin = SMAppService.mainApp.status == .enabled
    @State private var loginError: String?

    private var settings: AlertSettings { model.settings }

    var body: some View {
        Form {
            Section("Temperature") {
                menu("Warm alert", "thermometer.medium", .orange, $model.settings.warmCelsius,
                     Array(stride(from: 30, to: settings.overheatedCelsius, by: 1))) {
                    DisplayFormat.celsius($0, fractionDigits: 0)
                }
                menu("Overheating alert", "flame.fill", .red, $model.settings.overheatedCelsius,
                     Array(stride(from: settings.warmCelsius + 1, through: 55, by: 1))) {
                    DisplayFormat.celsius($0, fractionDigits: 0)
                }
            }
            Section("Drain and charging") {
                menu("Fast drain, per hour", "gauge.with.needle.fill", .purple, $model.settings.drainPercentPerHour,
                     Array(stride(from: 10, through: 60, by: 5))) {
                    DisplayFormat.percent($0)
                }
                menu("Low charge", "battery.25percent", .red, $model.settings.lowChargePercent,
                     Array(stride(from: 10, through: 50, by: 5))) {
                    DisplayFormat.percent(Double($0))
                }
                menu("High charge while plugged in", "clock.fill", .blue, $model.settings.fullHours,
                     Array(stride(from: 1, through: 12, by: 1))) {
                    Duration.seconds($0 * 3600).formatted(.units(allowed: [.hours], width: .wide))
                }
                Toggle(isOn: $model.settings.warnsAboutHeatAtHighCharge) {
                    SettingLabel("thermometer.sun.fill", .orange) {
                        Text("Warn above \(DisplayFormat.percent(Double(WearReport.highChargePercent))) charge from \(DisplayFormat.celsius(WearReport.warmCelsius, fractionDigits: 0))")
                    }
                }
                Toggle(isOn: $model.settings.remindsToUnplugAtLimit) {
                    SettingLabel("powerplug.fill", .green) {
                        Text("Remind me to unplug at \(DisplayFormat.percent(Double(settings.chargeLimitPercent)))")
                    }
                }
            }
            Section("General") {
                Toggle(isOn: Binding(get: { opensAtLogin }, set: setOpensAtLogin)) {
                    SettingLabel("arrow.right.circle.fill", .gray) { Text("Open at login") }
                }
                if let loginError {
                    Text(loginError).foregroundStyle(Palette.hot)
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 460)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func menu<Value: Hashable>(
        _ name: LocalizedStringKey,
        _ symbol: String,
        _ color: Color,
        _ value: Binding<Value>,
        _ options: [Value],
        format: @escaping (Value) -> String
    ) -> some View {
        Picker(selection: value) {
            ForEach(options, id: \.self) { Text(format($0)) }
        } label: {
            SettingLabel(symbol, color) { Text(name) }
        }
    }

    private func setOpensAtLogin(_ isOn: Bool) {
        do {
            if isOn {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            loginError = nil
        } catch {
            loginError = error.localizedDescription
        }
        opensAtLogin = SMAppService.mainApp.status == .enabled
    }
}

/// A white symbol on a coloured tile, then the name.
private struct SettingLabel: View {
    let symbol: String
    let color: Color
    let text: Text

    init(_ symbol: String, _ color: Color, text: () -> Text) {
        self.symbol = symbol
        self.color = color
        self.text = text()
    }

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.white)
                .frame(width: 20, height: 20)
                .background(color.gradient, in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                .accessibilityHidden(true)
            text
        }
    }
}
