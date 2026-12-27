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
    /// Less than this did not warm the battery: something the list cannot see did, such as the graphics chip.
    private static let worthNamingMilliwatts = 500.0
    private static let settingsKey = "alertSettings"
    private static let memoryKey = "alertMemory"
    private static let fullChargeKey = "fullChargeOnce"

    private(set) var reading: BatteryReading?
    private(set) var systemHealth: SystemHealthReport?
    private(set) var history = BatteryHistory()
    private(set) var chargeLimit: ChargeLimitState?
    private(set) var chargeLimitError: String?
    private(set) var isChangingChargeLimit = false
    /// Set while one full charge is under way. Saved, so the old limit comes back even after a restart.
    private(set) var fullCharge: FullChargeOnce? {
        didSet {
            guard fullCharge != oldValue else { return }
            if let fullCharge {
                save(fullCharge, forKey: Self.fullChargeKey)
            } else {
                defaults.removeObject(forKey: Self.fullChargeKey)
            }
        }
    }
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

    let energy: EnergyModel

    @ObservationIgnored private let reader: any BatteryReader
    @ObservationIgnored private let store: FileHistoryStore
    @ObservationIgnored private let notifier: AlertNotifier
    @ObservationIgnored private let systemChargeLimit = SystemChargeLimit()
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private var monitor: AlertMonitor
    @ObservationIgnored private var latestAlertHeldAt = Date.distantPast
    @ObservationIgnored private var systemHealthLoadedAt: Date?
    @ObservationIgnored private var canSaveHistory = false
    @ObservationIgnored private var readsSystem = true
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
        defaults: UserDefaults = .standard,
        energy: EnergyModel? = nil
    ) {
        self.energy = energy ?? EnergyModel()
        let settings = Self.saved(AlertSettings.self, forKey: Self.settingsKey, in: defaults) ?? AlertSettings()
        let memory = Self.saved(AlertMemory.self, forKey: Self.memoryKey, in: defaults) ?? AlertMemory()
        self.settings = settings
        self.reader = reader
        self.store = store
        self.notifier = notifier
        self.defaults = defaults
        monitor = AlertMonitor(rules: settings.makeRules(), memory: memory)
        snoozedUntil = memory.snoozedUntil
        fullCharge = Self.saved(FullChargeOnce.self, forKey: Self.fullChargeKey, in: defaults)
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

    /// Hot or draining fast: ending something hungry is what helps.
    var needsLessLoad: Bool {
        menuBarState == .warm || menuBarState == .overheated || latestAlert?.kind.isEasedByLessLoad == true
    }

    func followEnergy() async {
        guard readsSystem else { return }
        await energy.follow()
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
        // Forgotten only once the new limit holds: if macOS refuses, the old one still comes back.
        applyChargeLimit(limit) { [weak self] current in
            if current == limit { self?.fullCharge = nil }
        }
    }

    func chargeToFullOnce() {
        guard let limit = chargeLimit?.current, limit < ChargeLimitState.noLimit, !isChangingChargeLimit else { return }
        // Remembered before the change, so that quitting halfway cannot lose the old limit.
        fullCharge = FullChargeOnce(previousLimit: limit, startedAt: Date())
        applyChargeLimit(ChargeLimitState.noLimit) { [weak self] current in
            if let current, current != ChargeLimitState.noLimit { self?.fullCharge = nil }
        }
    }

    /// If macOS refuses, the full charge stays open and the next reading tries again.
    func endFullCharge() {
        guard let limit = fullCharge?.previousLimit, !isChangingChargeLimit else { return }
        applyChargeLimit(limit) { [weak self] current in
            if current == limit { self?.fullCharge = nil }
        }
    }

    private func followFullCharge(_ reading: BatteryReading) {
        guard var charge = fullCharge else { return }
        let isOver = charge.isOver(after: reading)
        fullCharge = charge
        guard isOver else { return }
        Task {
            // The person may have picked another limit in System Settings; that one stays.
            await refreshChargeLimit()
            endFullCharge()
        }
    }

    /// - Parameter completion: receives the limit macOS holds afterwards, if it can be read.
    private func applyChargeLimit(_ limit: Int, completion: @escaping (Int?) -> Void = { _ in }) {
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
            completion(chargeLimit?.current)
        }
    }

    /// The limit can also change in System Settings, so it is read again whenever the window opens.
    func refreshChargeLimit() async {
        guard readsSystem, !isChangingChargeLimit, let state = try? await systemChargeLimit.load(), !isChangingChargeLimit else { return }
        chargeLimit = state
        if state.current != ChargeLimitState.noLimit { fullCharge = nil }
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
            followFullCharge(reading)
            if latestAlert?.kind.isResolved(by: reading, lastHeldAt: latestAlertHeldAt, settings: settings) == true {
                latestAlert = nil
            }
            let others = [
                HealthTrend(records: history.healthRecords).alert,
                WearReport(samples: history.samples, endingAt: reading.date)?.summary
            ]
            let alerts = monitor.process(
                reading,
                others: others.compactMap { $0 },
                // Someone who asked for a full charge knows that it is high.
                muted: fullCharge == nil ? [] : [.highChargeHeat, .chargedEnough]
            )
            for alert in alerts {
                // The weekly report is news, not a warning: it has its own page in the window.
                if alert.kind != .weeklyReport { latestAlert = alert }
                deliver(alert)
            }
            if let latestAlert, monitor.active.contains(latestAlert.kind) { latestAlertHeldAt = reading.date }
            if !alerts.isEmpty {
                save(monitor.memory, forKey: Self.memoryKey)
            }
        } catch {
            errorMessage = error.localizedDescription
        }
        refreshSystemHealth()
    }

    /// Names the hungriest apps in the notification when ending them would help.
    private func deliver(_ alert: BatteryAlert) {
        guard alert.kind.isEasedByLessLoad else { return notifier.deliver(alert) }
        Task {
            let names = await EnergySampler.measureOnce()
                .filter { $0.milliwatts >= Self.worthNamingMilliwatts }
                .prefix(3).map(\.name)
            guard !names.isEmpty else { return notifier.deliver(alert) }
            let hungriest = String(localized: "Using most energy: \(names.formatted(.list(type: .and)))")
            notifier.deliver(BatteryAlert(kind: alert.kind, title: alert.title, message: "\(alert.message)\n\(hungriest)"))
        }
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
    static func demo(alert: BatteryAlert? = nil, reading: BatteryReading? = nil, isChargingToFull: Bool = false, energy: EnergyModel? = nil) -> BatteryModel {
        let model = BatteryModel(
            reader: IOKitBatteryReader(),
            store: FileHistoryStore(file: .temporaryDirectory.appending(path: "unused.json")),
            notifier: AlertNotifier(),
            defaults: UserDefaults(suiteName: "coolomb-demo-\(UUID().uuidString)") ?? UserDefaults(),
            energy: energy ?? .demo()
        )
        let readings = DemoData.readings(endingAt: Date())
        for reading in readings {
            _ = model.history.record(reading)
        }
        model.reading = reading ?? readings.last
        model.systemHealth = SystemHealthReport(maximumCapacityPercent: 91, condition: "Good")
        model.latestAlert = alert
        model.readsSystem = false
        model.chargeLimit = ChargeLimitState(options: [80, 85, 90, 95, 100], current: isChargingToFull ? 100 : 80)
        model.fullCharge = isChargingToFull ? FullChargeOnce(previousLimit: 80, startedAt: Date()) : nil
        return model
    }
    #endif
}

private extension BatteryAlert.Kind {
    var isEasedByLessLoad: Bool {
        switch self {
        case .warm, .overheated, .fastDrain, .highChargeHeat: true
        case .fastAging, .lowCharge, .chargedEnough, .fullForTooLong, .weeklyReport: false
        }
    }
}
