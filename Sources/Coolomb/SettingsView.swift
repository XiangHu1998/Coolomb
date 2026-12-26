import CoolombCore
import ServiceManagement
import SwiftUI

struct SettingsView: View {
    @Bindable var model: BatteryModel
    @State private var opensAtLogin = SMAppService.mainApp.status == .enabled
    @State private var loginError: String?

    var body: some View {
        Form {
            Section("Temperature") {
                stepper("Warm alert", $model.settings.warmCelsius, in: 30...45, step: 1) {
                    DisplayFormat.celsius($0, fractionDigits: 0)
                }
                stepper("Overheating alert", $model.settings.overheatedCelsius, in: 35...55, step: 1) {
                    DisplayFormat.celsius($0, fractionDigits: 0)
                }
            }
            Section("Drain and charging") {
                stepper("Fast drain, per hour", $model.settings.drainPercentPerHour, in: 10...60, step: 5) {
                    DisplayFormat.percent($0)
                }
                stepper("Low charge", $model.settings.lowChargePercent, in: 10...50, step: 5) {
                    DisplayFormat.percent(Double($0))
                }
                stepper("Full and plugged in, hours", $model.settings.fullHours, in: 1...12, step: 1) {
                    DisplayFormat.number($0)
                }
                Toggle(isOn: $model.settings.remindsToUnplugAtLimit) {
                    Text("Remind me to unplug at \(DisplayFormat.percent(Double(model.settings.chargeLimitPercent)))")
                }
            }
            Section("General") {
                Toggle("Open at login", isOn: Binding(get: { opensAtLogin }, set: setOpensAtLogin))
                if let loginError {
                    Text(loginError).foregroundStyle(Palette.hot)
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 440)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func stepper<Value: Strideable>(
        _ name: LocalizedStringKey,
        _ value: Binding<Value>,
        in range: ClosedRange<Value>,
        step: Value.Stride,
        format: @escaping (Value) -> String
    ) -> some View {
        Stepper(value: value, in: range, step: step) {
            HStack {
                Text(name)
                Spacer()
                Text(format(value.wrappedValue)).monospacedDigit().foregroundStyle(.secondary)
            }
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
