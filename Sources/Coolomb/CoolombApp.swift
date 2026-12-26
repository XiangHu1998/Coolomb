import SwiftUI

@main
struct CoolombApp: App {
    @State private var model = BatteryModel.live()

    var body: some Scene {
        MenuBarExtra {
            StatusView(model: model)
        } label: {
            HStack {
                Image(systemName: model.latestAlert == nil ? "battery.75percent" : "exclamationmark.triangle.fill")
                Text(model.menuBarText)
            }
            .accessibilityLabel("Coolomb，电池温度 \(model.menuBarText)")
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView(model: model)
        }
    }
}
