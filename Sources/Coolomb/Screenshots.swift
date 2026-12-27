#if DEBUG
import AppKit
import CoolombCore
import SwiftUI

/// Draws the app's views with made-up data into PNG files. Debug builds only;
/// see scripts/render-screenshots.sh.
@MainActor
enum Screenshots {
    static func renderIfRequested() {
        guard let folder = ProcessInfo.processInfo.environment["COOLOMB_SCREENSHOTS"] else { return }
        do {
            try render(into: URL(fileURLWithPath: folder))
            exit(0)
        } catch {
            FileHandle.standardError.write(Data("\(error)\n".utf8))
            exit(1)
        }
    }

    private static func render(into folder: URL) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var rule = TemperatureRule.warm(threshold: 35)
        let hot = DemoData.readings(endingAt: Date()).suffix(7).enumerated().compactMap { minute, reading in
            rule.evaluate(reading.warmed(to: 36.2, minute: minute))
        }
        let model = BatteryModel.demo()
        let states = [(false, false), (true, true), (true, false)].map { DemoData.reading(isPluggedIn: $0, isCharging: $1) }
        for (name, appearance) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
            try save(StatusView(model: model), "status-\(name)", appearance, folder)
            try save(StatusView(model: .demo(alert: hot.last)), "alert-\(name)", appearance, folder)
            let pages: [(String, HistoryPage)] = [("charge", .chart(.charge)), ("health", .chart(.health)), ("wear", .wear)]
            for (pageName, page) in pages {
                let view = HistoryView(history: model.history, settings: model.settings, page: page)
                try save(view.grouped().padding(12).frame(width: 344), "\(pageName)-\(name)", appearance, folder)
            }
            try save(StatusView(model: .demo(alert: hot.last, energy: .demo().demoStages())), "quitting-\(name)", appearance, folder)
            try save(StatusView(model: .demo(isChargingToFull: true)), "full-charge-\(name)", appearance, folder)
            for reading in states {
                try save(StatusView(model: .demo(reading: reading)), "\(reading.powerState)-\(name)", appearance, folder)
            }
            try save(IconSheet(), "icons-\(name)", appearance, folder)
            try save(AlertsView(model: model), "alert-settings-\(name)", appearance, folder)
        }
    }

    private static func save(
        _ view: some View, _ name: String, _ appearance: NSAppearance.Name, _ folder: URL
    ) throws {
        let host = NSHostingView(rootView: view.background(Color(nsColor: .windowBackgroundColor)))
        let window = NSWindow(contentRect: .zero, styleMask: .borderless, backing: .buffered, defer: false)
        window.appearance = NSAppearance(named: appearance)
        window.contentView = host
        window.setContentSize(host.fittingSize)
        host.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        guard let bitmap = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { throw CocoaError(.fileWriteUnknown) }
        host.cacheDisplay(in: host.bounds, to: bitmap)
        guard let png = bitmap.representation(using: .png, properties: [:]) else { throw CocoaError(.fileWriteUnknown) }
        try png.write(to: folder.appending(path: "\(name).png"))
    }
}

/// Every menu bar icon: power states across, charge levels down, plain, with an alert, warm and too hot.
private struct IconSheet: View {
    private let powerStates = [(false, false), (true, true), (true, false)]

    var body: some View {
        Grid(horizontalSpacing: 14, verticalSpacing: 8) {
            ForEach([5, 30, 55, 80, 100], id: \.self) { charge in
                GridRow {
                    ForEach(powerStates.indices, id: \.self) { index in
                        let (isPluggedIn, isCharging) = powerStates[index]
                        let reading = DemoData.reading(charge: charge, isPluggedIn: isPluggedIn, isCharging: isCharging)
                        Image(nsImage: BatteryIcon(reading: reading).menuBarImage(color: nil))
                        Image(nsImage: BatteryIcon(reading: reading, hasAlert: true).menuBarImage(color: nil))
                        Image(nsImage: BatteryIcon(reading: reading).menuBarImage(color: .systemOrange))
                        Image(nsImage: BatteryIcon(reading: reading).menuBarImage(color: .systemRed))
                    }
                }
            }
        }
        .padding(16)
    }
}

/// Six weeks of a plausible, made-up battery.
enum DemoData {
    static func reading(charge: Int = 80, isPluggedIn: Bool, isCharging: Bool) -> BatteryReading {
        BatteryReading(
            date: Date(), chargePercent: charge, isPluggedIn: isPluggedIn, isCharging: isCharging,
            temperatureCelsius: 30, cycleCount: 210, capacityMilliampHours: 5424,
            designCapacityMilliampHours: 6000, powerWatts: isCharging ? 42.5 : isPluggedIn ? 0 : -11.8
        )
    }

    static func readings(endingAt end: Date) -> [BatteryReading] {
        let step: TimeInterval = 10 * 60
        let count = 42 * 24 * 6
        return (0..<count).compactMap { index in
            let date = end.addingTimeInterval(-Double(count - 1 - index) * step)
            let hoursAgo = end.timeIntervalSince(date) / 3600
            // Asleep for seven hours of every day.
            guard !(9.0..<16.0).contains(hoursAgo.truncatingRemainder(dividingBy: 24)) else { return nil }
            let phase = (hoursAgo + 3.5).truncatingRemainder(dividingBy: 9) / 9
            let isCharging = phase > 0.6
            let charge = isCharging ? 80 - (phase - 0.6) / 0.4 * 46 : 34 + phase / 0.6 * 46
            let wobble = sin(hoursAgo * 1.7) * 1.2 + sin(hoursAgo * 0.43) * 1.6
            return BatteryReading(
                date: date,
                chargePercent: Int(charge.rounded()),
                isPluggedIn: isCharging,
                isCharging: isCharging,
                temperatureCelsius: 30 + wobble + (isCharging ? 2.2 : 0),
                cycleCount: 210 - Int(hoursAgo / 48),
                capacityMilliampHours: Int(6000 * (0.904 + hoursAgo / 24 * 0.0003 + sin(hoursAgo) * 0.0015)),
                designCapacityMilliampHours: 6000,
                powerWatts: isCharging ? 42.5 : -11.8
            )
        }
    }
}

private extension BatteryReading {
    func warmed(to celsius: Double, minute: Int) -> BatteryReading {
        BatteryReading(
            date: Date(timeIntervalSinceReferenceDate: Double(minute) * 60),
            chargePercent: chargePercent, isPluggedIn: isPluggedIn, isCharging: isCharging,
            temperatureCelsius: celsius, cycleCount: cycleCount,
            capacityMilliampHours: capacityMilliampHours,
            designCapacityMilliampHours: designCapacityMilliampHours, powerWatts: powerWatts
        )
    }
}
#endif
