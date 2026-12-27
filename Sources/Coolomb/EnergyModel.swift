import AppKit
import CoolombCore
import CoolombSystem
import Observation

/// Ranks what uses the most energy, and ends an app or process when asked.
@MainActor
@Observable
final class EnergyModel {
    enum QuitStage {
        /// A bare process gets no chance to save, so its first click only asks.
        case confirming
        case quitting
        /// Still there after a normal quit, perhaps asking about unsaved work.
        case refused
    }

    private static let pause: Duration = .seconds(5)
    private static let patience = 10

    /// Nil until the first measurement is done.
    private(set) var consumers: [EnergyConsumer]?
    private(set) var stages: [EnergyConsumer.ID: QuitStage] = [:]
    /// Rows stay put under the pointer, so a click cannot land on another process.
    @ObservationIgnored var isPointerInside = false
    @ObservationIgnored private var targets: [EnergyConsumer.ID: Target] = [:]

    /// Measures until the calling task is cancelled, which happens when the window closes.
    func follow() async {
        stages = stages.filter { $0.value == .quitting }
        while !Task.isCancelled {
            let latest = await EnergySampler.consumers()
            if !isPointerInside || consumers == nil { consumers = latest }
            try? await Task.sleep(for: Self.pause)
        }
    }

    func quit(_ consumer: EnergyConsumer) {
        guard consumer.canQuit else { return }
        switch stages[consumer.id] {
        case .quitting:
            return
        case .refused:
            guard let target = targets[consumer.id] else { return }
            end(target, of: consumer, force: true)
        case .confirming:
            guard let target = targets[consumer.id] else { return }
            end(target, of: consumer, force: false)
        case nil:
            let target = Target(consumer)
            targets[consumer.id] = target
            if target.savesBeforeQuitting {
                end(target, of: consumer, force: false)
            } else {
                stages[consumer.id] = .confirming
            }
        }
    }

    func cancelQuit(_ consumer: EnergyConsumer) {
        guard stages[consumer.id] != .quitting else { return }
        stages[consumer.id] = nil
        targets[consumer.id] = nil
    }

    private func end(_ target: Target, of consumer: EnergyConsumer, force: Bool) {
        stages[consumer.id] = .quitting
        target.end(force: force)
        Task {
            for _ in 0..<Self.patience where target.isRunning {
                try? await Task.sleep(for: .milliseconds(500))
            }
            if target.isRunning {
                stages[consumer.id] = .refused
            } else {
                stages[consumer.id] = nil
                targets[consumer.id] = nil
                consumers?.removeAll { $0.id == consumer.id }
            }
        }
    }

    /// What to end, fixed at the first click so that later steps reach the same app or process.
    private struct Target {
        private let app: NSRunningApplication?
        private let processes: [RunningProcess]

        init(_ consumer: EnergyConsumer) {
            let main = consumer.appPath.flatMap { appPath in
                consumer.processes
                    .filter { $0.path?.hasPrefix(appPath + "/Contents/MacOS/") == true }
                    .compactMap { NSRunningApplication(processIdentifier: $0.pid) }
                    .first { $0.activationPolicy != .prohibited }
            }
            app = main
            processes = main == nil ? consumer.processes.compactMap { RunningProcess(pid: $0.pid) } : []
        }

        /// macOS asks an app to quit the same way as its own Quit command, including the save dialog.
        var savesBeforeQuitting: Bool { app != nil }

        var isRunning: Bool {
            if let app { return !app.isTerminated }
            return processes.contains(where: \.isRunning)
        }

        func end(force: Bool) {
            if let app {
                _ = force ? app.forceTerminate() : app.terminate()
            } else {
                processes.forEach { $0.end(force: force) }
            }
        }
    }

    #if DEBUG
    static func demo() -> EnergyModel {
        let model = EnergyModel()
        let samples: [(String, String?, Double, Bool)] = [
            ("Xcode", "/Applications/Xcode.app", 184.2, true), ("node", nil, 96.5, true),
            ("Safari", "/Applications/Safari.app", 41.8, true), ("WindowServer", nil, 22.4, false),
            ("Mail", "/System/Applications/Mail.app", 6.3, true)
        ]
        model.consumers = samples.enumerated().map { index, sample in
            let process = ProcessEnergy(pid: Int32(index), userID: 501, impact: sample.2, command: sample.0)
            return EnergyConsumer(id: sample.0, name: sample.0, appPath: sample.1, processes: [process], canQuit: sample.3)
        }
        return model
    }

    func demoStages() -> EnergyModel {
        stages = ["Xcode": .refused, "node": .confirming, "Safari": .quitting]
        return self
    }
    #endif
}
