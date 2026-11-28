import Foundation

/// One fetch of a device's battery. Field names match HistoryRecord.
nonisolated struct BatteryReading: Equatable, Sendable {
    let timestamp: Date
    let level: Int               // %
    let designCapacity: Int      // mAh
    let nominalMaxCapacity: Int  // mAh
    let rawMaxCapacity: Int      // mAh
    let cycleCount: Int
    let temperature: Int         // 1/100 °C
    let systemPower: Int         // mW
    let batteryPower: Int        // mW, negative while discharging
    let batterySerial: String
    let osVersion: String
    let osBuild: String
}

// In an extension, so that the memberwise initializer stays available.
extension BatteryReading {
    /// Decodes the two entries, each a property list. A missing or mistyped key throws a DecodingError.
    nonisolated init(battery: Data, pack: Data, osVersion: String, osBuild: String, timestamp: Date) throws {
        let decoder = PropertyListDecoder()
        let battery = try decoder.decode(AppleSmartBattery.self, from: battery)
        let pack = try decoder.decode(AppleSmartBatteryPack.self, from: pack)
        self.timestamp = timestamp
        level = battery.CurrentCapacity
        designCapacity = battery.BatteryData.DesignCapacity
        nominalMaxCapacity = battery.BatteryData.NominalChargeCapacity
        rawMaxCapacity = battery.BatteryData.AppleRawMaxCapacity
        cycleCount = battery.CycleCount
        temperature = pack.BatteryData.Temperature
        systemPower = battery.PowerTelemetryData.SystemLoad
        batteryPower = battery.PowerTelemetryData.BatteryPower
        batterySerial = battery.Serial
        self.osVersion = osVersion
        self.osBuild = osBuild
    }

    /// The current full charge capacity in mAh, by the chosen definition.
    nonisolated func maxCapacity(_ definition: MaxCapacityDefinition) -> Int {
        definition == .nominal ? nominalMaxCapacity : rawMaxCapacity
    }

    /// Max capacity over design capacity, in percent and unrounded; nil when the design capacity is not positive.
    nonisolated func health(_ definition: MaxCapacityDefinition) -> Double? {
        guard designCapacity > 0 else { return nil }
        return Double(maxCapacity(definition)) / Double(designCapacity) * 100
    }
}

extension DecodingError {
    /// The missing or mistyped key as a dotted path, such as BatteryData.DesignCapacity;
    /// nil when the data was not a property list of the expected shape at all.
    nonisolated var keyPath: String? {
        let path: [any CodingKey]
        switch self {
        case .keyNotFound(let key, let context): path = context.codingPath + [key]
        case .typeMismatch(_, let context), .valueNotFound(_, let context), .dataCorrupted(let context): path = context.codingPath
        @unknown default: return nil
        }
        return path.isEmpty ? nil : path.map(\.stringValue).joined(separator: ".")
    }
}
