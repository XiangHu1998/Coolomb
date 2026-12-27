import CoolombCore
import Darwin
import Foundation

/// Measures the energy each process uses, from the counters macOS keeps for it.
/// They cover the processor, not the screen, and macOS hides them for other users' processes.
public actor EnergySampler {
    /// Averaging over this long keeps the figures steady enough to read.
    private static let window: TimeInterval = 30

    private var snapshots: [EnergySnapshot] = []

    public init() {}

    /// The average since an earlier call, at most half a minute ago. Nil on the first call.
    public func consumers() -> [EnergyConsumer]? {
        let now = Self.snapshot()
        snapshots.removeAll { now.time - $0.time > Self.window }
        defer { snapshots.append(now) }
        guard !snapshots.isEmpty else { return nil }
        return EnergyRanking.consumers(from: now.energy(since: snapshots), ownPID: getpid())
    }

    /// One measurement of a few seconds, for when no window is following along.
    public static func measureOnce() async -> [EnergyConsumer] {
        let sampler = EnergySampler()
        _ = await sampler.consumers()
        try? await Task.sleep(for: .seconds(3))
        return await sampler.consumers() ?? []
    }

    private static func snapshot() -> EnergySnapshot {
        var pids = [Int32](repeating: 0, count: Int(proc_listallpids(nil, 0)) + 64)
        let count = proc_listallpids(&pids, Int32(pids.count * MemoryLayout<Int32>.size))
        var processes: [Int32: EnergySnapshot.Usage] = [:]
        for pid in pids.prefix(Int(max(count, 0))) {
            processes[pid] = usage(of: pid)
        }
        return EnergySnapshot(time: ProcessInfo.processInfo.systemUptime, processes: processes)
    }

    private static func usage(of pid: Int32) -> EnergySnapshot.Usage? {
        var info = rusage_info_v6()
        let result = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) {
                proc_pid_rusage(pid, RUSAGE_INFO_V6, $0)
            }
        }
        guard result == 0, let path = RunningProcess.path(of: pid) else { return nil }
        return EnergySnapshot.Usage(startedAt: info.ri_proc_start_abstime, nanojoules: info.ri_energy_nj, path: path)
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

    /// Nil as well if the number has passed to another program since the measurement.
    public init?(_ measured: ProcessEnergy) {
        self.init(pid: measured.pid)
        guard path == measured.path else { return nil }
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
