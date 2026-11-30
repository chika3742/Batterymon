#if DEBUG
import Foundation
import SwiftData

extension DeviceManager {
    /// Kept for the life of the preview process: a context does not keep its container alive.
    private static var previewContainers: [ModelContainer] = []

    /// For previews: a manager on an empty in-memory store whose Mac has the given result. With external devices,
    /// it also has an iPhone and an iPad in each state, and a deleted iPhone that is connected.
    static func preview(_ result: Result<BatteryReading, FetchError>?, withExternalDevices: Bool = false) -> DeviceManager {
        let container = Store.makeContainer(inMemory: true)
        previewContainers.append(container)
        let context = ModelContext(container)
        if withExternalDevices {
            // Read before the last launch: only its latest history record is known.
            let device = Device(udid: "PREVIEW-IPAD-2", kind: .iPad, name: "iPad (2)", addedAt: .now)
            context.insert(device)
            let reading = BatteryReading.previewIPad
            context.insert(HistoryRecord(
                device: device, day: "2026-11-27", timestamp: .now.addingTimeInterval(-86400), cycleCount: 262,
                designCapacity: reading.designCapacity, rawMaxCapacity: reading.rawMaxCapacity,
                nominalMaxCapacity: reading.nominalMaxCapacity, batterySerial: "PREVIEW-SERIAL", osVersion: "27.2",
                osBuild: "26B131"))
            try? context.save()
        }
        let manager = DeviceManager(context: context, dayTimeZone: .current)
        manager.addMac("PREVIEW-MAC")
        if let result { manager.handle("PREVIEW-MAC", result) }
        guard withExternalDevices else { return manager }

        let external: [(DeviceID, DeviceKind, String, BatteryReading)] = [
            ("PREVIEW-IPHONE", .iPhone, "iPhone", .previewIPhone),
            ("PREVIEW-IPAD", .iPad, "iPad", .previewIPad),
            ("PREVIEW-IPHONE-2", .iPhone, "iPhone (2)", .previewIPhone.aged(by: 7200)),
            ("PREVIEW-IPHONE-3", .iPhone, "iPhone (3)", .previewIPhone),
        ]
        for (id, kind, name, reading) in external {
            // iPhone (2) is offline since launch, so that its icon shows at once; its values are two hours old.
            if id != "PREVIEW-IPHONE-2" { manager.setListed(id, true) }
            manager.addDevice(id, kind: kind, name: name)
            manager.handle(id, .success(reading))
        }
        manager.handle("PREVIEW-IPAD", .failure(FetchError(reason: .noResponse, code: "lockdown -7")))
        // Deleted while connected: listed for re-adding.
        manager.delete("PREVIEW-IPHONE-3")
        return manager
    }
}

extension BatteryReading {
    /// Made-up values with a dummy serial.
    static let preview = BatteryReading(
        timestamp: .now, level: 80, designCapacity: 5100, nominalMaxCapacity: 4534, rawMaxCapacity: 4367,
        cycleCount: 455, temperature: 3012, systemPower: 8700, batteryPower: -200, batterySerial: "PREVIEW-SERIAL",
        osVersion: "27.2", osBuild: "26B131")

    static let previewIPhone = BatteryReading(
        timestamp: .now.addingTimeInterval(-180), level: 45, designCapacity: 3652, nominalMaxCapacity: 3350,
        rawMaxCapacity: 3357, cycleCount: 335, temperature: 2350, systemPower: 1500, batteryPower: -1400,
        batterySerial: "PREVIEW-SERIAL", osVersion: "27.2.1", osBuild: "26C55")

    static let previewIPad = BatteryReading(
        timestamp: .now.addingTimeInterval(-30), level: 18, designCapacity: 7544, nominalMaxCapacity: 6582,
        rawMaxCapacity: 6385, cycleCount: 263, temperature: 2150, systemPower: 3000, batteryPower: 2500,
        batterySerial: "PREVIEW-SERIAL", osVersion: "27.2.1", osBuild: "26C55")

    func aged(by seconds: TimeInterval) -> BatteryReading {
        BatteryReading(
            timestamp: timestamp.addingTimeInterval(-seconds), level: level, designCapacity: designCapacity,
            nominalMaxCapacity: nominalMaxCapacity, rawMaxCapacity: rawMaxCapacity, cycleCount: cycleCount,
            temperature: temperature, systemPower: systemPower, batteryPower: batteryPower,
            batterySerial: batterySerial, osVersion: osVersion, osBuild: osBuild)
    }
}
#endif
