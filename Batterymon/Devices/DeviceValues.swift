import Foundation

/// What the screens show for a device: a reading's values or, for a device not read since launch, the capacities and
/// cycle count of its latest history record, with the rest unknown.
nonisolated struct DeviceValues {
    let timestamp: Date
    let level: Int?                // %
    let designCapacity: Int        // mAh
    let nominalMaxCapacity: Int    // mAh
    let rawMaxCapacity: Int        // mAh
    let cycleCount: Int
    let temperature: Int?          // 1/100 °C
    let systemPower: Int?          // mW
    let batteryPower: Int?         // mW, negative while discharging
    let osVersion: String?
    let osBuild: String?

    init(_ reading: BatteryReading) {
        timestamp = reading.timestamp
        level = reading.level
        designCapacity = reading.designCapacity
        nominalMaxCapacity = reading.nominalMaxCapacity
        rawMaxCapacity = reading.rawMaxCapacity
        cycleCount = reading.cycleCount
        temperature = reading.temperature
        systemPower = reading.systemPower
        batteryPower = reading.batteryPower
        osVersion = reading.osVersion
        osBuild = reading.osBuild
    }

    @MainActor init(_ record: HistoryRecord) {
        timestamp = record.timestamp
        level = nil
        designCapacity = record.designCapacity
        nominalMaxCapacity = record.nominalMaxCapacity
        rawMaxCapacity = record.rawMaxCapacity
        cycleCount = record.cycleCount
        temperature = nil
        systemPower = nil
        batteryPower = nil
        osVersion = nil
        osBuild = nil
    }

    /// The current full charge capacity in mAh, by the chosen definition.
    func maxCapacity(_ definition: MaxCapacityDefinition) -> Int {
        definition == .nominal ? nominalMaxCapacity : rawMaxCapacity
    }

    /// Max capacity over design capacity, in percent and unrounded; nil when the design capacity is not positive.
    func health(_ definition: MaxCapacityDefinition) -> Double? {
        guard designCapacity > 0 else { return nil }
        return Double(maxCapacity(definition)) / Double(designCapacity) * 100
    }
}
