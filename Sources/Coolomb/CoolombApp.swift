import AppKit
import CoolombCore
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
                MenuBarIcon(state: model.menuBarState, reading: model.reading)
                Text(model.menuBarText)
            }
            .accessibilityLabel(Text("Coolomb, battery temperature \(model.menuBarText)"))
            .accessibilityValue(model.reading.map { Text($0.powerState.name) } ?? Text(verbatim: ""))
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView(model: model)
        }
    }
}

/// Turns orange or red when the battery is warm or too hot.
/// The menu bar ignores colours set on a view, so the image carries its own.
private struct MenuBarIcon: View {
    let state: BatteryModel.MenuBarState
    let reading: BatteryReading?

    var body: some View {
        Image(nsImage: BatteryIcon(reading: reading, hasAlert: state == .alert).menuBarImage(color: color))
    }

    private var color: NSColor? {
        switch state {
        case .normal, .alert: nil
        case .warm: .systemOrange
        case .overheated: .systemRed
        }
    }
}
