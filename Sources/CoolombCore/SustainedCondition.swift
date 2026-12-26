import Foundation

/// Tracks whether a condition has held without interruption for a given time.
struct SustainedCondition {
    private let duration: TimeInterval
    private let longestGap: TimeInterval
    private var startedAt: Date?
    private var lastSeenAt: Date?

    /// - Parameter longestGap: a longer silence between readings (the Mac slept) restarts the clock.
    init(duration: TimeInterval, longestGap: TimeInterval = .infinity) {
        self.duration = duration
        self.longestGap = longestGap
    }

    mutating func update(isTrue: Bool, at date: Date) -> Bool {
        guard isTrue else {
            startedAt = nil
            lastSeenAt = nil
            return false
        }
        if let lastSeenAt, date.timeIntervalSince(lastSeenAt) > longestGap {
            startedAt = nil
        }
        lastSeenAt = date
        let start = startedAt ?? date
        startedAt = start
        return date.timeIntervalSince(start) >= duration
    }
}
