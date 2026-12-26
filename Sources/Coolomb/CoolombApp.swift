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
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView(model: model)
        }
    }
}

/// A battery that shows its level, and turns orange or red when the battery is warm or too hot.
/// The menu bar ignores colours set on a view, so a coloured symbol has to be an image of its own.
private struct MenuBarIcon: View {
    let state: BatteryModel.MenuBarState
    let reading: BatteryReading?

    var body: some View {
        switch state {
        case .normal: Image(systemName: batterySymbol)
        case .alert: Image(systemName: "exclamationmark.triangle.fill")
        case .warm: coloured(batterySymbol, .systemOrange)
        case .overheated: coloured(batterySymbol, .systemRed)
        }
    }

    private var batterySymbol: String {
        guard let reading else { return "battery.0percent" }
        if reading.isCharging { return "battery.100percent.bolt" }
        let quarter = Int((Double(reading.chargePercent) / 25).rounded()) * 25
        return "battery.\(quarter)percent"
    }

    private func coloured(_ symbol: String, _ color: NSColor) -> Image {
        let configuration = NSImage.SymbolConfiguration(paletteColors: [color])
        guard let image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?
            .withSymbolConfiguration(configuration)
        else { return Image(systemName: symbol) }
        image.isTemplate = false
        return Image(nsImage: image)
    }
}
