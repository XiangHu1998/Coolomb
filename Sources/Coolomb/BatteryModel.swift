import CoolombCore
import CoolombSystem
import Foundation
import Observation

/// Reads the battery once a minute, and at once when the power source changes, and shares the result with the views.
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
    private(set) var chargeLimit: ChargeLimitState?
    private(set) var chargeLimitError: String?
    private(set) var isChangingChargeLimit = false
    private(set) var latestAlert: BatteryAlert?
    private(set) var errorMessage: String?
    private(set) var snoozedUntil: Date?

    var settings: AlertSettings {
        didSet {
            guard settings != oldValue else { return }
            monitor.replaceRules(settings.makeRules())
            save(settings, forKey: Self.settingsKey)
        }
    }

    @ObservationIgnored private let reader: any BatteryReader
    @ObservationIgnored private let store: FileHistoryStore
    @ObservationIgnored private let notifier: AlertNotifier
    @ObservationIgnored private let systemChargeLimit = SystemChargeLimit()
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private var monitor: AlertMonitor
    @ObservationIgnored private var systemHealthLoadedAt: Date?
    @ObservationIgnored private var canSaveHistory = false
    @ObservationIgnored private var readsChargeLimit = true
    @ObservationIgnored private var powerSourceObserver: PowerSourceObserver?
    @ObservationIgnored private var followUp: Task<Void, Never>?

    static func live() -> BatteryModel {
        let model = BatteryModel(
            reader: IOKitBatteryReader(),
            store: .inApplicationSupport(),
            notifier: AlertNotifier()
        )
        model.start()
        return model
    }

    init(
        reader: any BatteryReader,
        store: FileHistoryStore,
        notifier: AlertNotifier,
        defaults: UserDefaults = .standard
    ) {
        let settings = Self.saved(AlertSettings.self, forKey: Self.settingsKey, in: defaults) ?? AlertSettings()
        let memory = Self.saved(AlertMemory.self, forKey: Self.memoryKey, in: defaults) ?? AlertMemory()
        self.settings = settings
        self.reader = reader
        self.store = store
        self.notifier = notifier
        self.defaults = defaults
        monitor = AlertMonitor(rules: settings.makeRules(), memory: memory)
        snoozedUntil = memory.snoozedUntil
    }

    private static func saved<Value: Decodable>(_ type: Value.Type, forKey key: String, in defaults: UserDefaults) -> Value? {
        defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(type, from: $0) }
    }

    private func save(_ value: some Encodable, forKey key: String) {
        defaults.set(try? JSONEncoder().encode(value), forKey: key)
    }

    var menuBarText: String {
        guard let reading else { return "--" }
        return DisplayFormat.celsius(reading.temperatureCelsius, fractionDigits: 0)
    }

    enum MenuBarState {
        case normal, alert, warm, overheated
    }

    var menuBarState: MenuBarState {
        if let temperature = reading?.temperatureCelsius {
            if temperature >= settings.overheatedCelsius { return .overheated }
            if temperature >= settings.warmCelsius { return .warm }
        }
        return latestAlert == nil ? .normal : .alert
    }

    func snoozeUntilTomorrow() {
        let tomorrow = Calendar.current.startOfDay(for: Date()).addingTimeInterval(24 * 3600)
        monitor.snooze(until: tomorrow)
        save(monitor.memory, forKey: Self.memoryKey)
        snoozedUntil = tomorrow
        latestAlert = nil
    }

    func setChargeLimit(_ limit: Int) {
        guard limit != chargeLimit?.current, !isChangingChargeLimit else { return }
        isChangingChargeLimit = true
        Task {
            do {
                chargeLimit = try await systemChargeLimit.set(limit)
                chargeLimitError = nil
            } catch {
                chargeLimit = try? await systemChargeLimit.load()
                chargeLimitError = error.localizedDescription
            }
            isChangingChargeLimit = false
        }
    }

    /// The limit can also change in System Settings, so it is read again whenever the window opens.
    func refreshChargeLimit() async {
        guard readsChargeLimit, !isChangingChargeLimit, let state = try? await systemChargeLimit.load(), !isChangingChargeLimit else { return }
        chargeLimit = state
    }

    func dismissAlert() {
        latestAlert = nil
    }

    private func start() {
        do {
            history = try store.load()
            canSaveHistory = true
        } catch {
            errorMessage = String(localized: "Could not read the history: \(error.localizedDescription)")
        }
        notifier.requestPermission()
        powerSourceObserver = PowerSourceObserver { [weak self] in
            MainActor.assumeIsolated { self?.powerSourceChanged() }
        }
        Task { await refreshChargeLimit() }
        Task {
            while true {
                refresh()
                try? await Task.sleep(for: Self.interval)
            }
        }
    }

    /// The battery reports that it is charging a few seconds after the adapter is connected, so look twice.
    private func powerSourceChanged() {
        refresh()
        followUp?.cancel()
        followUp = Task {
            guard (try? await Task.sleep(for: .seconds(5))) != nil else { return }
            refresh()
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
                save(monitor.memory, forKey: Self.memoryKey)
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

    #if DEBUG
    /// Made-up data for screenshots. Reads nothing from the battery and saves nothing.
    static func demo(alert: BatteryAlert? = nil, reading: BatteryReading? = nil) -> BatteryModel {
        let model = BatteryModel(
            reader: IOKitBatteryReader(),
            store: FileHistoryStore(file: .temporaryDirectory.appending(path: "unused.json")),
            notifier: AlertNotifier(),
            defaults: UserDefaults(suiteName: "coolomb-demo-\(UUID().uuidString)") ?? UserDefaults()
        )
        let readings = DemoData.readings(endingAt: Date())
        for reading in readings {
            _ = model.history.record(reading)
        }
        model.reading = reading ?? readings.last
        model.systemHealth = SystemHealthReport(maximumCapacityPercent: 91, condition: "Good")
        model.latestAlert = alert
        model.readsChargeLimit = false
        model.chargeLimit = ChargeLimitState(options: [80, 85, 90, 95, 100], current: 80)
        return model
    }
    #endif
}
