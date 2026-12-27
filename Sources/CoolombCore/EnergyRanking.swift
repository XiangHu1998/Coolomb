import Foundation

/// What every readable process had used in total at one moment.
public struct EnergySnapshot: Sendable {
    public struct Usage: Sendable {
        /// Tells a process apart from a later one with the same number.
        public let startedAt: UInt64
        public let nanojoules: UInt64
        public let path: String

        public init(startedAt: UInt64, nanojoules: UInt64, path: String) {
            self.startedAt = startedAt
            self.nanojoules = nanojoules
            self.path = path
        }
    }

    /// Seconds on a clock that only moves forward.
    public let time: TimeInterval
    public let processes: [Int32: Usage]

    public init(time: TimeInterval, processes: [Int32: Usage]) {
        self.time = time
        self.processes = processes
    }

    /// The average power of each process since the first of the earlier snapshots that has it, so a new one shows up soon.
    /// - Parameter earlier: the oldest first.
    public func energy(since earlier: [EnergySnapshot]) -> [ProcessEnergy] {
        processes.compactMap { pid, now in
            guard let first = earlier.first(where: { $0.processes[pid]?.startedAt == now.startedAt }),
                  let before = first.processes[pid], now.nanojoules >= before.nanojoules
            else { return nil }
            let seconds = time - first.time
            guard seconds > 0 else { return nil }
            let milliwatts = Double(now.nanojoules - before.nanojoules) / 1_000_000 / seconds
            return ProcessEnergy(pid: pid, milliwatts: milliwatts, path: now.path)
        }
    }
}

public struct ProcessEnergy: Equatable, Sendable {
    public let pid: Int32
    /// Also the milliwatt-hours it uses in an hour at this rate.
    public let milliwatts: Double
    public let path: String

    public init(pid: Int32, milliwatts: Double, path: String) {
        self.pid = pid
        self.milliwatts = milliwatts
        self.path = path
    }
}

/// An app with all its helper processes, or a single process that belongs to no app.
public struct EnergyConsumer: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    /// The app's bundle, or nil for a single process.
    public let appPath: String?
    public let processes: [ProcessEnergy]
    /// False for parts of macOS and Coolomb itself.
    public let canQuit: Bool

    public init(id: String, name: String, appPath: String?, processes: [ProcessEnergy], canQuit: Bool) {
        self.id = id
        self.name = name
        self.appPath = appPath
        self.processes = processes
        self.canQuit = canQuit
    }

    public var milliwatts: Double { processes.reduce(0) { $0 + $1.milliwatts } }
}

public enum EnergyRanking {
    /// Everything that used energy, the hungriest first.
    public static func consumers(from processes: [ProcessEnergy], ownPID: Int32) -> [EnergyConsumer] {
        Dictionary(grouping: processes) { appPath(of: $0.path) ?? "pid \($0.pid)" }
            .map { id, members in
                let app = appPath(of: members[0].path)
                let path = app ?? members[0].path
                return EnergyConsumer(
                    id: id,
                    name: name(of: path, isApp: app != nil),
                    appPath: app,
                    processes: members.sorted { $0.pid < $1.pid },
                    canQuit: !members.contains { $0.pid == ownPID } && !isPartOfMacOS(path)
                )
            }
            .filter { $0.milliwatts > 0 }
            .sorted { $0.milliwatts == $1.milliwatts ? $0.id < $1.id : $0.milliwatts > $1.milliwatts }
    }

    private static func name(of path: String, isApp: Bool) -> String {
        let file = URL(fileURLWithPath: path)
        return (isApp ? file.deletingPathExtension() : file).lastPathComponent
    }

    /// The outermost app: a browser's helpers are small apps inside the browser's own bundle.
    static func appPath(of path: String) -> String? {
        guard let end = path.range(of: ".app/")?.lowerBound else { return nil }
        // Compilers inside Xcode run for any build, so they are not Xcode itself.
        guard !path.contains("/Contents/Developer/") else { return nil }
        return path[..<end] + ".app"
    }

    /// Ending these can log the person out or upset the system. Apps that come with macOS are fine to quit.
    static func isPartOfMacOS(_ path: String) -> Bool {
        if path.hasPrefix("/System/") {
            return !path.contains("/System/Applications/")
        }
        return ["/usr/libexec/", "/usr/sbin/", "/sbin/", "/Library/Apple/"].contains { path.hasPrefix($0) }
    }
}
