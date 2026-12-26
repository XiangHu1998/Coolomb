import CoolombCore
import ServiceManagement
import SwiftUI

struct SettingsView: View {
    @Bindable var model: BatteryModel
    @State private var opensAtLogin = SMAppService.mainApp.status == .enabled
    @State private var loginError: String?

    var body: some View {
        Form {
            Section("温度") {
                Stepper("偏高提醒：\(Int(model.settings.warmCelsius))°C", value: $model.settings.warmCelsius, in: 30...45)
                Stepper("过热警告：\(Int(model.settings.overheatedCelsius))°C", value: $model.settings.overheatedCelsius, in: 35...55)
            }
            Section("掉电与充电") {
                Stepper(
                    "掉电过快：每小时 \(Int(model.settings.drainPercentPerHour))%",
                    value: $model.settings.drainPercentPerHour, in: 10...60, step: 5
                )
                Stepper("低电量提醒：\(model.settings.lowChargePercent)%", value: $model.settings.lowChargePercent, in: 10...50, step: 5)
                Stepper("满电提醒：\(Int(model.settings.fullHours)) 小时", value: $model.settings.fullHours, in: 1...12)
                Toggle("充到 \(model.settings.chargeLimitPercent)% 时提醒拔掉电源", isOn: $model.settings.remindsToUnplugAtLimit)
            }
            Section("通用") {
                Toggle("登录时打开", isOn: Binding(get: { opensAtLogin }, set: setOpensAtLogin))
                if let loginError {
                    Text(loginError).foregroundStyle(.red)
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 420)
        .fixedSize(horizontal: false, vertical: true)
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
