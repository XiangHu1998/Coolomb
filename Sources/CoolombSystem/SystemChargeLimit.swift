import CoolombCore
import Foundation
import PowerUIBridge

public struct ChargeLimitState: Equatable, Sendable {
    public static let noLimit = 100

    public let options: [Int]
    /// 100 when there is no limit.
    public let current: Int

    public init(options: [Int], current: Int) {
        self.options = Set(options + [current, Self.noLimit]).sorted()
        self.current = current
    }
}

public enum ChargeLimitError: LocalizedError, Equatable {
    case unavailable
    case notKept(Int)

    public var errorDescription: String? {
        switch self {
        case .unavailable:
            String(localized: "This version of macOS has no charge limit Coolomb can change.")
        case .notKept(let limit):
            String(localized: "macOS did not accept a limit of \(DisplayFormat.percent(Double(limit))).")
        }
    }
}

/// The charge limit in System Settings > Battery. Calls wait for a system service, so they run off the main actor.
public actor SystemChargeLimit {
    private lazy var client = PUBChargeLimitClient(name: "Coolomb")

    public init() {}

    public func load() throws -> ChargeLimitState {
        guard let client else { throw ChargeLimitError.unavailable }
        return ChargeLimitState(
            options: try client.availableLimits().map(\.intValue),
            current: try client.currentLimit().intValue
        )
    }

    /// Sets the limit, then reads it back: what the caller shows is what macOS holds.
    /// Reads again for up to two seconds, in case the change takes a moment to show.
    public func set(_ limit: Int) async throws -> ChargeLimitState {
        guard let client else { throw ChargeLimitError.unavailable }
        try client.setLimit(limit)
        var state = try load()
        for _ in 0..<5 where state.current != limit {
            try await Task.sleep(for: .milliseconds(400))
            state = try load()
        }
        guard state.current == limit else { throw ChargeLimitError.notKept(limit) }
        return state
    }
}
