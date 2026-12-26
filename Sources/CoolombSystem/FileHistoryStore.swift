import CoolombCore
import Foundation

/// Keeps the history in one JSON file on this Mac.
public struct FileHistoryStore {
    private let file: URL

    public init(file: URL) {
        self.file = file
    }

    public static func inApplicationSupport() -> FileHistoryStore {
        FileHistoryStore(file: URL.applicationSupportDirectory.appending(path: "Coolomb/history.json"))
    }

    /// An unreadable file is set aside, never overwritten.
    public func load() throws -> BatteryHistory {
        guard FileManager.default.fileExists(atPath: file.path) else { return BatteryHistory() }
        let data = try Data(contentsOf: file)
        do {
            return try JSONDecoder().decode(BatteryHistory.self, from: data)
        } catch {
            let name = "history-unreadable-\(Int(Date().timeIntervalSince1970)).json"
            try FileManager.default.moveItem(at: file, to: file.deletingLastPathComponent().appending(path: name))
            return BatteryHistory()
        }
    }

    public func save(_ history: BatteryHistory) throws {
        try FileManager.default.createDirectory(
            at: file.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try JSONEncoder().encode(history).write(to: file, options: .atomic)
    }
}
