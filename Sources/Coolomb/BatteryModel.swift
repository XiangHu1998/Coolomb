import CoolombCore
import CoolombSystem
import Foundation
import Observation

/// Reads the battery once a minute and shares the result with the views.
@MainActor
@Observable
final class BatteryModel {
    /// macOS refreshes these values about once a minute.
    private static let interval: Duration = .seconds(60)
    private static let systemHealthLifetime: TimeInterval = 12 * 3600
    private static let settingsKey = "alertSettings"
    private static let memoryKey = "alertMemory"

    private(set) var reading: BatteryReading?
    private(set) var systemHealth: SystemHealthReport?
    private(set) var history = BatteryHistory()
    private(set) var latestAlert: BatteryAlert?
    private(set) var errorMessage: String?
    private(set) var snoozedUntil: Date?

    var settings: AlertSettings {
        didSet {
            guard settings != oldValue else { return }
            monitor.replaceRules(settings.makeRules())
            Self.save(settings, forKey: Self.settingsKey)
        }
    }

    @ObservationIgnored private let reader: any BatteryReader
    @ObservationIgnored private let store: FileHistoryStore
    @ObservationIgnored private let notifier: AlertNotifier
    @ObservationIgnored private var monitor: AlertMonitor
    @ObservationIgnored private var systemHealthLoadedAt: Date?
    @ObservationIgnored private var canSaveHistory = false

    static func live() -> BatteryModel {
        let model = BatteryModel(
            reader: IOKitBatteryReader(),
            store: .inApplicationSupport(),
            notifier: AlertNotifier()
        )
        model.start()
        return model
    }

    init(reader: any BatteryReader, store: FileHistoryStore, notifier: AlertNotifier) {
        let settings = Self.saved(AlertSettings.self, forKey: Self.settingsKey) ?? AlertSettings()
        let memory = Self.saved(AlertMemory.self, forKey: Self.memoryKey) ?? AlertMemory()
        self.settings = settings
        self.reader = reader
        self.store = store
        self.notifier = notifier
        monitor = AlertMonitor(rules: settings.makeRules(), memory: memory)
        snoozedUntil = memory.snoozedUntil
    }

    private static func saved<Value: Decodable>(_ type: Value.Type, forKey key: String) -> Value? {
        UserDefaults.standard.data(forKey: key).flatMap { try? JSONDecoder().decode(type, from: $0) }
    }

    private static func save(_ value: some Encodable, forKey key: String) {
        UserDefaults.standard.set(try? JSONEncoder().encode(value), forKey: key)
    }

    var menuBarText: String {
        guard let reading else { return "--" }
        return String(format: "%.0f°", reading.temperatureCelsius)
    }

    func snoozeUntilTomorrow() {
        let tomorrow = Calendar.current.startOfDay(for: Date()).addingTimeInterval(24 * 3600)
        monitor.snooze(until: tomorrow)
        Self.save(monitor.memory, forKey: Self.memoryKey)
        snoozedUntil = tomorrow
        latestAlert = nil
    }

    func dismissAlert() {
        latestAlert = nil
    }

    private func start() {
        do {
            history = try store.load()
            canSaveHistory = true
        } catch {
            errorMessage = "无法读取历史记录：\(error.localizedDescription)"
        }
        notifier.requestPermission()
        Task {
            while true {
                refresh()
                try? await Task.sleep(for: Self.interval)
            }
        }
    }

    private func refresh() {
        do {
            let reading = try reader.read()
            self.reading = reading
            errorMessage = nil
            if history.record(reading), canSaveHistory {
                try store.save(history)
            }
            let healthAlert = HealthTrend(records: history.healthRecords).alert
            let alerts = monitor.process(reading, healthAlert: healthAlert)
            for alert in alerts {
                latestAlert = alert
                notifier.deliver(alert)
            }
            if !alerts.isEmpty {
                Self.save(monitor.memory, forKey: Self.memoryKey)
            }
        } catch {
            errorMessage = error.localizedDescription
        }
        refreshSystemHealth()
    }

    private func refreshSystemHealth() {
        if let systemHealthLoadedAt, Date().timeIntervalSince(systemHealthLoadedAt) < Self.systemHealthLifetime { return }
        systemHealthLoadedAt = Date()
        Task {
            systemHealth = await Task.detached { try? SystemHealthReport.load() }.value
        }
    }
}
