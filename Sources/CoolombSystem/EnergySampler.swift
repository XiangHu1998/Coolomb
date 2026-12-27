import CoolombCore
import Darwin
import Foundation

/// Measures every process for about two seconds with `top`, which may see all users' processes without a password.
public enum EnergySampler {
    private static let timeLimit: TimeInterval = 15

    public static func consumers() async -> [EnergyConsumer] {
        await Task.detached(priority: .utility) {
            guard let (output, topPID) = try? runTop() else { return [] }
            // Without top itself, which runs only for this measurement.
            let processes = ProcessEnergy.parse(topOutput: output).filter { $0.pid != topPID }.map { process in
                var process = process
                process.path = RunningProcess.path(of: process.pid)
                return process
            }
            return EnergyRanking.consumers(from: processes, userID: getuid(), ownPID: getpid())
        }.value
    }

    private static func runTop() throws -> (output: String, pid: Int32) {
        let top = Process()
        let output = Pipe()
        top.executableURL = URL(fileURLWithPath: "/usr/bin/top")
        top.arguments = ["-l", "2", "-s", "2", "-stats", "pid,uid,power,command"]
        top.environment = ["LC_ALL": "C"]
        top.standardOutput = output
        top.standardError = FileHandle.nullDevice
        try top.run()
        let deadline = DispatchWorkItem { top.terminate() }
        DispatchQueue.global().asyncAfter(deadline: .now() + timeLimit, execute: deadline)
        defer { deadline.cancel() }
        let data = try output.fileHandleForReading.readToEnd() ?? Data()
        top.waitUntilExit()
        return (String(decoding: data, as: UTF8.self), top.processIdentifier)
    }
}

/// A process that can be told apart from a later one with the same number.
public struct RunningProcess: Equatable, Sendable {
    public let pid: Int32
    private let startedAt: UInt64
    private let path: String

    /// Nil if the process is gone, or belongs to another user.
    public init?(pid: Int32) {
        var info = proc_bsdinfo()
        let size = Int32(MemoryLayout<proc_bsdinfo>.size)
        guard proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &info, size) == size,
              info.pbi_uid == getuid(),
              info.pbi_status != UInt32(SZOMB),
              let path = Self.path(of: pid)
        else { return nil }
        self.pid = pid
        startedAt = info.pbi_start_tvsec * 1_000_000 + info.pbi_start_tvusec
        self.path = path
    }

    public var isRunning: Bool { RunningProcess(pid: pid) == self }

    /// Asks the process to stop, or stops it at once. Does nothing if the number now belongs to another process.
    public func end(force: Bool) {
        guard isRunning else { return }
        kill(pid, force ? SIGKILL : SIGTERM)
    }

    static func path(of pid: Int32) -> String? {
        var buffer = [CChar](repeating: 0, count: 4 * Int(MAXPATHLEN))
        guard proc_pidpath(pid, &buffer, UInt32(buffer.count)) > 0 else { return nil }
        return String(cString: buffer)
    }
}
