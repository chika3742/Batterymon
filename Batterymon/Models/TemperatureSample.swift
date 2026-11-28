import Foundation
import SwiftData

/// The temperature of one reading, kept for the daily aggregation.
@Model final class TemperatureSample {
    var device: Device?
    var timestamp: Date
    var temperature: Int  // 1/100 °C

    init(device: Device, timestamp: Date, temperature: Int) {
        self.device = device
        self.timestamp = timestamp
        self.temperature = temperature
    }
}
