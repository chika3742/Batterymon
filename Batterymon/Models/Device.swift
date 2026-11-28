import Foundation
import SwiftData

enum DeviceKind: String, Codable {
    case mac, iPhone, iPad

    /// From lockdown's DeviceClass; nil for anything but an iPhone or iPad.
    nonisolated init?(deviceClass: String) {
        switch deviceClass {
        case "iPhone": self = .iPhone
        case "iPad": self = .iPad
        default: return nil
        }
    }
}

@Model final class Device {
    @Attribute(.unique) var udid: String  // Mac: IOPlatformUUID
    var kind: DeviceKind
    var name: String?                     // nil for the Mac, whose name is read live
    var addedAt: Date
    @Relationship(deleteRule: .cascade, inverse: \HistoryRecord.device)
    var history: [HistoryRecord] = []
    @Relationship(deleteRule: .cascade, inverse: \TemperatureSample.device)
    var temperatureSamples: [TemperatureSample] = []

    init(udid: String, kind: DeviceKind, name: String?, addedAt: Date) {
        self.udid = udid
        self.kind = kind
        self.name = name
        self.addedAt = addedAt
    }
}
