import SwiftUI

@main
struct CoolombApp: App {
    @State private var model: BatteryModel

    init() {
        #if DEBUG
        Screenshots.renderIfRequested()
        #endif
        _model = State(initialValue: .live())
    }

    var body: some Scene {
        MenuBarExtra {
            StatusView(model: model)
        } label: {
            HStack {
                Image(systemName: menuBarSymbol)
                Text(model.menuBarText)
            }
            .accessibilityLabel(Text("Coolomb, battery temperature \(model.menuBarText)"))
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView(model: model)
        }
    }

    private var menuBarSymbol: String {
        if model.latestAlert != nil { return "exclamationmark.triangle.fill" }
        guard let reading = model.reading else { return "battery.0percent" }
        if reading.isCharging { return "battery.100percent.bolt" }
        let quarter = Int((Double(reading.chargePercent) / 25).rounded()) * 25
        return "battery.\(quarter)percent"
    }
}
