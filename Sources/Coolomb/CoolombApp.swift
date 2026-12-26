import AppKit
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
                MenuBarIcon(state: model.menuBarState)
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

/// A thermometer, so it is not mistaken for the system's battery icon.
/// The menu bar ignores colours set on a view, so a coloured symbol has to be an image of its own.
private struct MenuBarIcon: View {
    let state: BatteryModel.MenuBarState

    var body: some View {
        switch state {
        case .normal: Image(systemName: "thermometer.medium")
        case .alert: Image(systemName: "exclamationmark.triangle.fill")
        case .warm: coloured("thermometer.high", .systemOrange)
        case .overheated: coloured("thermometer.sun.fill", .systemRed)
        }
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
