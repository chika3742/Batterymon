import Foundation

// The two IORegistry entries, with only the keys Batterymon uses. The Mac, iPhone and iPad share this layout.
// Property names are the IORegistry keys, so a DecodingError's coding path names the key as it appears there.
// Collectors decode off the main actor, hence nonisolated.

nonisolated struct AppleSmartBattery: Decodable {
    nonisolated struct BatteryDataDictionary: Decodable {
        let DesignCapacity: Int         // mAh
        let NominalChargeCapacity: Int  // mAh
        let AppleRawMaxCapacity: Int    // mAh
    }

    nonisolated struct PowerTelemetryDataDictionary: Decodable {
        let SystemLoad: Int    // mW
        let BatteryPower: Int  // mW, negative while discharging
    }

    let CurrentCapacity: Int  // %
    let CycleCount: Int
    let Serial: String
    let BatteryData: BatteryDataDictionary
    let PowerTelemetryData: PowerTelemetryDataDictionary
}

nonisolated struct AppleSmartBatteryPack: Decodable {
    nonisolated struct BatteryDataDictionary: Decodable {
        let Temperature: Int  // 1/100 °C
    }

    let BatteryData: BatteryDataDictionary
}
