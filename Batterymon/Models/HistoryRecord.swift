import Foundation
import SwiftData

/// One per device and day: each reading inserts a new record, and #Unique replaces that day's record.
@Model final class HistoryRecord {
    #Unique<HistoryRecord>([\.device, \.day])

    var device: Device?
    var day: String              // "yyyy-MM-dd" in the dayTimeZone
    var timestamp: Date
    var cycleCount: Int
    var designCapacity: Int      // mAh
    var rawMaxCapacity: Int      // mAh
    var nominalMaxCapacity: Int  // mAh
    var batterySerial: String
    var osVersion: String
    var osBuild: String
    var temperatureMax: Int?     // 1/100 °C, nil until aggregated
    var temperatureMin: Int?
    var temperatureAverage: Int?

    init(
        device: Device, day: String, timestamp: Date, cycleCount: Int, designCapacity: Int,
        rawMaxCapacity: Int, nominalMaxCapacity: Int, batterySerial: String, osVersion: String, osBuild: String
    ) {
        self.device = device
        self.day = day
        self.timestamp = timestamp
        self.cycleCount = cycleCount
        self.designCapacity = designCapacity
        self.rawMaxCapacity = rawMaxCapacity
        self.nominalMaxCapacity = nominalMaxCapacity
        self.batterySerial = batterySerial
        self.osVersion = osVersion
        self.osBuild = osBuild
    }
}
