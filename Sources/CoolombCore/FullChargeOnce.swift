import Foundation

/// One full charge before going out: remembers the limit to bring back, and decides when.
public struct FullChargeOnce: Equatable, Codable, Sendable {
    private static let nearlyFullPercent = 95
    /// Long enough to carry the Mac to another socket.
    private static let unpluggedGrace: TimeInterval = 10 * 60
    /// In case the person changes their mind and leaves the Mac plugged in.
    private static let longestWait: TimeInterval = 12 * 3600

    public let previousLimit: Int
    private let startedAt: Date
    private var wasPluggedIn = false
    private var unpluggedAt: Date?

    public init(previousLimit: Int, startedAt: Date) {
        self.previousLimit = previousLimit
        self.startedAt = startedAt
    }

    /// Whether the previous limit should come back now.
    public mutating func isOver(after reading: BatteryReading) -> Bool {
        if reading.date.timeIntervalSince(startedAt) >= Self.longestWait { return true }
        guard !reading.isPluggedIn else {
            wasPluggedIn = true
            unpluggedAt = nil
            return false
        }
        guard wasPluggedIn else { return false }
        let unplugged = unpluggedAt ?? reading.date
        unpluggedAt = unplugged
        return reading.chargePercent >= Self.nearlyFullPercent
            || reading.date.timeIntervalSince(unplugged) >= Self.unpluggedGrace
    }
}
