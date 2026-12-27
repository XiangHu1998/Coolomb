import Foundation

/// One running process and how much energy it is using.
public struct ProcessEnergy: Equatable, Sendable {
    public let pid: Int32
    public let userID: UInt32
    /// The "Energy Impact" figure that Activity Monitor and `top` use. It has no unit.
    public let impact: Double
    public let command: String
    /// Unknown for a few processes that macOS keeps private.
    public var path: String?

    public init(pid: Int32, userID: UInt32, impact: Double, command: String, path: String? = nil) {
        self.pid = pid
        self.userID = userID
        self.impact = impact
        self.command = command
        self.path = path
    }

    /// Reads the last sample printed by `top -stats pid,uid,power,command`.
    /// Earlier samples have nothing to compare with, so their figures mean nothing.
    public static func parse(topOutput: String) -> [ProcessEnergy] {
        let lines = topOutput.split(whereSeparator: \.isNewline)
        guard let header = lines.lastIndex(where: { $0.trimmingPrefix(while: \.isWhitespace).hasPrefix("PID") }) else { return [] }
        return lines[lines.index(after: header)...].compactMap { line in
            let columns = line.split(maxSplits: 3, whereSeparator: \.isWhitespace)
            guard columns.count == 4,
                  // top can mark a pid with a trailing sign.
                  let pid = Int32(columns[0].prefix(while: \.isNumber)),
                  let userID = UInt32(columns[1]),
                  let impact = Double(columns[2])
            else { return nil }
            return ProcessEnergy(
                pid: pid, userID: userID, impact: impact, command: columns[3].trimmingCharacters(in: .whitespaces)
            )
        }
    }
}

/// An app with all its helper processes, or a single process that belongs to no app.
public struct EnergyConsumer: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    /// The app's bundle, or nil for a single process.
    public let appPath: String?
    public let processes: [ProcessEnergy]
    /// False for parts of macOS, other users' processes and Coolomb itself.
    public let canQuit: Bool

    public init(id: String, name: String, appPath: String?, processes: [ProcessEnergy], canQuit: Bool) {
        self.id = id
        self.name = name
        self.appPath = appPath
        self.processes = processes
        self.canQuit = canQuit
    }

    public var impact: Double { processes.reduce(0) { $0 + $1.impact } }
}

public enum EnergyRanking {
    private static let leastImpact = 1.0

    /// Apps and processes worth showing, the hungriest first.
    public static func consumers(from processes: [ProcessEnergy], userID: UInt32, ownPID: Int32) -> [EnergyConsumer] {
        Dictionary(grouping: processes) { process in
            process.path.flatMap(appPath) ?? "pid \(process.pid)"
        }
        .map { id, members in
            let first = members[0]
            let app = first.path.flatMap(appPath)
            return EnergyConsumer(
                id: id,
                name: name(app: app, process: first),
                appPath: app,
                processes: members.sorted { $0.pid < $1.pid },
                canQuit: members.contains { $0.userID == userID }
                    && !members.contains { $0.pid == ownPID }
                    && !isPartOfMacOS(app ?? first.path)
            )
        }
        .filter { $0.impact >= leastImpact }
        .sorted { $0.impact == $1.impact ? $0.id < $1.id : $0.impact > $1.impact }
    }

    private static func name(app: String?, process: ProcessEnergy) -> String {
        if let app { return URL(fileURLWithPath: app).deletingPathExtension().lastPathComponent }
        return process.path.map { URL(fileURLWithPath: $0).lastPathComponent } ?? process.command
    }

    /// The outermost app: a browser's helpers are small apps inside the browser's own bundle.
    static func appPath(of path: String) -> String? {
        guard let end = path.range(of: ".app/")?.lowerBound else { return nil }
        // Compilers inside Xcode run for any build, so they are not Xcode itself.
        guard !path.contains("/Contents/Developer/") else { return nil }
        return path[..<end] + ".app"
    }

    /// Ending these can log the person out or upset the system. Apps that come with macOS are fine to quit.
    static func isPartOfMacOS(_ path: String?) -> Bool {
        guard let path else { return true }
        if path.hasPrefix("/System/") {
            return !path.contains("/System/Applications/")
        }
        return ["/usr/libexec/", "/usr/sbin/", "/sbin/", "/Library/Apple/"].contains { path.hasPrefix($0) }
    }
}
