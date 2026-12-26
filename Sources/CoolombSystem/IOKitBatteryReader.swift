import CoolombCore
import Foundation
import IOKit

public struct IOKitBatteryReader: BatteryReader {
    public init() {}

    public func read() throws -> BatteryReading {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSmartBattery"))
        guard service != IO_OBJECT_NULL else { throw BatteryReadError.noBattery }
        defer { IOObjectRelease(service) }

        var properties: Unmanaged<CFMutableDictionary>?
        let result = IORegistryEntryCreateCFProperties(service, &properties, kCFAllocatorDefault, 0)
        guard result == KERN_SUCCESS,
              let values = properties?.takeRetainedValue() as? [String: Any]
        else { throw BatteryReadError.noBattery }
        return try SmartBatteryProperties(values).reading(at: Date())
    }
}
