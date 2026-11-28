import Foundation
import SwiftData
import Testing
@testable import Batterymon

struct StoreTests {
    let container: ModelContainer
    let context: ModelContext

    init() {
        container = Store.makeContainer(inMemory: true)
        context = ModelContext(container)
    }

    private func record(_ device: Device, day: String, cycleCount: Int) -> HistoryRecord {
        HistoryRecord(
            device: device, day: day, timestamp: .now, cycleCount: cycleCount, designCapacity: 5000,
            rawMaxCapacity: 4500, nominalMaxCapacity: 4600, batterySerial: "S", osVersion: "27.2", osBuild: "27C1")
    }

    @Test func sameDeviceAndDayKeepsOnlyTheLatestRecord() throws {
        let mac = Device(udid: "mac", kind: .mac, name: nil, addedAt: .now)
        let phone = Device(udid: "phone", kind: .iPhone, name: "iPhone", addedAt: .now)
        context.insert(mac)
        context.insert(phone)
        context.insert(record(mac, day: "2026-11-28", cycleCount: 1))
        context.insert(record(phone, day: "2026-11-28", cycleCount: 1))
        try context.save()
        context.insert(record(mac, day: "2026-11-28", cycleCount: 2))
        context.insert(record(mac, day: "2026-11-29", cycleCount: 3))
        try context.save()

        let records = try context.fetch(FetchDescriptor<HistoryRecord>())
            .map { "\($0.device?.udid ?? "-") \($0.day) \($0.cycleCount)" }.sorted()
        #expect(records == ["mac 2026-11-28 2", "mac 2026-11-29 3", "phone 2026-11-28 1"])
    }

    @Test func deletingADeviceDeletesItsHistoryAndSamples() throws {
        let phone = Device(udid: "phone", kind: .iPhone, name: "iPhone", addedAt: .now)
        let pad = Device(udid: "pad", kind: .iPad, name: "iPad", addedAt: .now)
        for device in [phone, pad] {
            context.insert(device)
            context.insert(record(device, day: "2026-11-28", cycleCount: 1))
            context.insert(TemperatureSample(device: device, timestamp: .now, temperature: 3000))
        }
        try context.save()
        context.delete(phone)
        try context.save()

        #expect(try context.fetch(FetchDescriptor<HistoryRecord>()).map { $0.device?.udid } == ["pad"])
        #expect(try context.fetch(FetchDescriptor<TemperatureSample>()).map { $0.device?.udid } == ["pad"])
    }

    @Test func blacklistKeepsOneRowPerUDID() throws {
        context.insert(BlacklistedDevice(udid: "phone", blacklistedAt: .distantPast))
        try context.save()
        context.insert(BlacklistedDevice(udid: "phone", blacklistedAt: .now))
        try context.save()

        let rows = try context.fetch(FetchDescriptor<BlacklistedDevice>(predicate: #Predicate { $0.udid == "phone" }))
        #expect(rows.count == 1)
        #expect(rows.first?.blacklistedAt != .distantPast)
    }
}
