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
        // The window can close under the pointer, and then nothing reports that the pointer left.
        isPointerInside = false
        let sampler = EnergySampler()
        while !Task.isCancelled {
            let latest = await sampler.consumers()
            if let latest, !isPointerInside || consumers == nil { consumers = latest }
            // The first figures come sooner; later ones average over a longer time.
            try? await Task.sleep(for: latest == nil ? .seconds(2) : Self.pause)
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
            let running = consumer.processes.filter { RunningProcess($0) != nil }
            let main = consumer.appPath.flatMap { appPath in
                running
                    .filter { $0.path.hasPrefix(appPath + "/Contents/MacOS/") }
                    .compactMap { NSRunningApplication(processIdentifier: $0.pid) }
                    .first { $0.activationPolicy != .prohibited }
            }
            app = main
            processes = main == nil ? running.compactMap(RunningProcess.init) : []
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
            ("Xcode", "/Applications/Xcode.app", 5240, true), ("node", nil, 1860, true),
            ("Safari", "/Applications/Safari.app", 735, true), ("Spotlight", nil, 212, false),
            ("Mail", "/System/Applications/Mail.app", 48, true)
        ]
        model.consumers = samples.enumerated().map { index, sample in
            let process = ProcessEnergy(pid: Int32(index), milliwatts: sample.2, path: sample.0)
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
