import Foundation
import Testing
@testable import Batterymon

struct ParsingTests {
    /// Capacities and cycles measured on 2026-11-26 (basic design, appendix), with the health rounded to 0.1 %.
    /// Only the iPad's temperature was measured.
    struct Sample: Sendable {
        let device: String
        let design, nominal, raw, cycles, temperature: Int
        let nominalHealth, rawHealth: Double
    }

    // nonisolated: @Test(arguments:) reads it outside the main actor.
    nonisolated static let samples = [
        Sample(device: "Mac", design: 5100, nominal: 4534, raw: 4367, cycles: 455, temperature: 3012, nominalHealth: 88.9, rawHealth: 85.6),
        Sample(device: "iPhone", design: 3652, nominal: 3350, raw: 3357, cycles: 334, temperature: 2650, nominalHealth: 91.7, rawHealth: 91.9),
        Sample(device: "iPad", design: 7544, nominal: 6582, raw: 6385, cycles: 262, temperature: 2079, nominalHealth: 87.2, rawHealth: 84.6),
    ]

    // Minimal entries holding only the keys Batterymon reads, with a dummy serial.
    static func battery(_ s: Sample) -> [String: Any] {
        [
            "CurrentCapacity": 80, "CycleCount": s.cycles, "Serial": "DUMMY-SERIAL",
            "BatteryData": ["DesignCapacity": s.design, "NominalChargeCapacity": s.nominal, "AppleRawMaxCapacity": s.raw],
            "PowerTelemetryData": ["SystemLoad": 208, "BatteryPower": -208],
        ]
    }

    static func pack(_ s: Sample) -> [String: Any] {
        ["BatteryData": ["Temperature": s.temperature]]
    }

    static func plist(_ entry: [String: Any]) throws -> Data {
        try PropertyListSerialization.data(fromPropertyList: entry, format: .binary, options: 0)
    }

    static func reading(battery: [String: Any], pack: [String: Any]) throws -> BatteryReading {
        try BatteryReading(
            battery: plist(battery), pack: plist(pack), osVersion: "27.2", osBuild: "27C1", timestamp: .distantPast)
    }

    @Test(arguments: samples)
    func decodesEveryDevice(_ s: Sample) throws {
        let reading = try Self.reading(battery: Self.battery(s), pack: Self.pack(s))
        #expect(reading == BatteryReading(
            timestamp: .distantPast, level: 80, designCapacity: s.design, nominalMaxCapacity: s.nominal,
            rawMaxCapacity: s.raw, cycleCount: s.cycles, temperature: s.temperature, systemPower: 208,
            batteryPower: -208, batterySerial: "DUMMY-SERIAL", osVersion: "27.2", osBuild: "27C1"))
        #expect(try (#require(reading.health(.nominal)) * 10).rounded() / 10 == s.nominalHealth)
        #expect(try (#require(reading.health(.raw)) * 10).rounded() / 10 == s.rawHealth)
    }

    @Test func healthIsNilWithoutADesignCapacity() throws {
        var battery = Self.battery(Self.samples[0])
        battery["BatteryData"] = ["DesignCapacity": 0, "NominalChargeCapacity": 4534, "AppleRawMaxCapacity": 4367]
        let reading = try Self.reading(battery: battery, pack: Self.pack(Self.samples[0]))
        #expect(reading.health(.nominal) == nil)
        #expect(reading.health(.raw) == nil)
    }

    /// One key of one entry removed (value nil) or replaced.
    struct BrokenKey: Sendable {
        let inPack: Bool
        let path: String
        let value: (any Sendable)?
    }

    @Test(arguments: [
        BrokenKey(inPack: false, path: "CurrentCapacity", value: nil),
        BrokenKey(inPack: false, path: "BatteryData.DesignCapacity", value: nil),
        BrokenKey(inPack: false, path: "PowerTelemetryData", value: nil),
        BrokenKey(inPack: true, path: "BatteryData.Temperature", value: nil),
        BrokenKey(inPack: false, path: "Serial", value: 1),
        BrokenKey(inPack: false, path: "CycleCount", value: "455"),
        BrokenKey(inPack: true, path: "BatteryData.Temperature", value: "hot"),
        // Too large for Int. The Mac hands negative values over signed (checked in step 3), so this guards other sources.
        BrokenKey(inPack: false, path: "PowerTelemetryData.BatteryPower", value: UInt64.max - 207),
    ])
    func brokenKeyIsNamed(_ broken: BrokenKey) throws {
        func replacing(_ keys: ArraySlice<Substring>, in entry: [String: Any]) -> [String: Any] {
            var entry = entry
            let key = String(keys.first!)
            if keys.count == 1 {
                entry[key] = broken.value
            } else {
                entry[key] = replacing(keys.dropFirst(), in: entry[key] as! [String: Any])
            }
            return entry
        }
        let sample = Self.samples[0]
        let keys = broken.path.split(separator: ".")[...]
        let battery = broken.inPack ? Self.battery(sample) : replacing(keys, in: Self.battery(sample))
        let pack = broken.inPack ? replacing(keys, in: Self.pack(sample)) : Self.pack(sample)

        let error = try #require(throws: DecodingError.self) { try Self.reading(battery: battery, pack: pack) }
        #expect(error.keyPath == broken.path)
    }

    @Test func dataThatIsNotAnEntryHasNoKeyPath() throws {
        let notAnEntry = try PropertyListSerialization.data(fromPropertyList: ["a"], format: .binary, options: 0)
        let error = try #require(throws: DecodingError.self) {
            try BatteryReading(battery: notAnEntry, pack: notAnEntry, osVersion: "", osBuild: "", timestamp: .distantPast)
        }
        #expect(error.keyPath == nil)
    }
}
