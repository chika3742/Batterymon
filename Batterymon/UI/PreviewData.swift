#if DEBUG
import Foundation
import SwiftData

extension DeviceManager {
    /// Kept for the life of the preview: a context does not keep its container alive.
    private static let previewContainer = Store.makeContainer(inMemory: true)

    /// For previews: a manager on an empty in-memory store whose Mac has the given result.
    static func preview(_ result: Result<BatteryReading, FetchError>?) -> DeviceManager {
        let manager = DeviceManager(context: ModelContext(previewContainer), dayTimeZone: .current)
        manager.addMac("PREVIEW-MAC")
        if let result { manager.handle("PREVIEW-MAC", result) }
        return manager
    }
}

extension BatteryReading {
    /// Made-up values with a dummy serial.
    static let preview = BatteryReading(
        timestamp: .now, level: 80, designCapacity: 5100, nominalMaxCapacity: 4534, rawMaxCapacity: 4367,
        cycleCount: 455, temperature: 3012, systemPower: 8700, batteryPower: -200, batterySerial: "PREVIEW-SERIAL",
        osVersion: "27.2", osBuild: "26B131")
}
#endif
