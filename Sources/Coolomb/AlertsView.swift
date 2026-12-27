import CoolombCore
import ServiceManagement
import SwiftUI

/// Every alert Coolomb can send, and when. Laid out like a page of System Settings.
struct AlertsView: View {
    @Bindable var model: BatteryModel
    @State private var opensAtLogin = SMAppService.mainApp.status == .enabled
    @State private var loginError: String?

    private var settings: AlertSettings { model.settings }

    var body: some View {
        Form {
            Section {
                menu("Warm alert", "When the battery stays at \(celsius(settings.warmCelsius)) or more for 5 minutes.",
                     .warm, .orange, $model.settings.warmCelsius,
                     Array(stride(from: 30, to: settings.overheatedCelsius, by: 1)), format: celsius)
                menu("Heat alert", "When the battery stays at \(celsius(settings.overheatedCelsius)) or more for 1 minute.",
                     .heat, .red, $model.settings.overheatedCelsius,
                     Array(stride(from: settings.warmCelsius + 1, through: 55, by: 1)), format: celsius)
                Toggle(isOn: $model.settings.warnsAboutHeatAtHighCharge) {
                    AlertLabel(
                        "Warm and highly charged alert",
                        "When the battery is above \(percent(WearReport.highChargeThreshold)) and at \(celsius(WearReport.warmCelsius)) or more for 30 minutes.",
                        .warmCharged, .orange
                    )
                }
            } header: {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 10) {
                        Image(nsImage: NSApp.applicationIconImage)
                            .resizable()
                            .frame(width: 44, height: 44)
                            .accessibilityHidden(true)
                        Text("Coolomb sends you a notification when any of these happens.")
                            .font(.body)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Text("Temperature alerts")
                }
            }
            Section {
                menu("Fast drain alert", "When the battery loses \(DisplayFormat.percent(settings.drainPercentPerHour)) or more an hour.",
                     .fastDrain, .purple, $model.settings.drainPercentPerHour,
                     Array(stride(from: 10, through: 60, by: 5))) { DisplayFormat.percent($0) }
                menu("Low charge alert", "When the charge falls to \(percent(settings.lowChargePercent)) on battery.",
                     .lowCharge, .red, $model.settings.lowChargePercent,
                     Array(stride(from: 10, through: 50, by: 5)), format: percent)
                menu("High charge alert", "When the Mac stays plugged in above \(percent(FullForTooLongRule.highPercent)) for \(hours(settings.fullHours)).",
                     .highCharge, .blue, $model.settings.fullHours,
                     Array(stride(from: 1, through: 12, by: 1)), format: hours)
                Toggle(isOn: $model.settings.remindsToUnplugAtLimit) {
                    AlertLabel(
                        "Unplug alert", "When charging reaches \(percent(settings.chargeLimitPercent)).",
                        .unplug, .green
                    )
                }
            } header: {
                Text("Charge alerts")
            } footer: {
                Text("Coolomb also alerts you when health drops fast, and sends a report once a week.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    // In line with the section titles.
                    .padding(.horizontal, 10)
            }
            Section("General") {
                Toggle(isOn: Binding(get: { opensAtLogin }, set: setOpensAtLogin)) {
                    AlertLabel("Open at login", nil, .login, .gray)
                }
                if let loginError {
                    Text(loginError).foregroundStyle(Palette.hot)
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 460)
        .fixedSize(horizontal: false, vertical: true)
        .navigationTitle("Coolomb Alerts")
    }

    private func celsius(_ value: Double) -> String { DisplayFormat.celsius(value, fractionDigits: 0) }

    private func percent(_ value: Int) -> String { DisplayFormat.percent(Double(value)) }

    private func hours(_ value: Double) -> String {
        Duration.seconds(value * 3600).formatted(.units(allowed: [.hours], width: .wide))
    }

    private func menu<Value: Hashable>(
        _ name: LocalizedStringKey,
        _ detail: LocalizedStringKey,
        _ glyph: Glyph,
        _ color: Color,
        _ value: Binding<Value>,
        _ options: [Value],
        format: @escaping (Value) -> String
    ) -> some View {
        Picker(selection: value) {
            ForEach(options, id: \.self) { Text(format($0)) }
        } label: {
            AlertLabel(name, detail, glyph, color)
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

/// A white glyph on a coloured tile, then the name and when it applies.
private struct AlertLabel: View {
    let name: LocalizedStringKey
    let detail: LocalizedStringKey?
    let glyph: Glyph
    let color: Color

    init(_ name: LocalizedStringKey, _ detail: LocalizedStringKey?, _ glyph: Glyph, _ color: Color) {
        self.name = name
        self.detail = detail
        self.glyph = glyph
        self.color = color
    }

    var body: some View {
        HStack(spacing: 10) {
            GlyphView(glyph: glyph, size: 17)
                .foregroundStyle(.white)
                .frame(width: 24, height: 24)
                .background(color.gradient, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                if let detail {
                    Text(detail)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}
