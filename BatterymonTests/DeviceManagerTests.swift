import Foundation
import SwiftData
import Testing
@testable import Batterymon

struct DeviceManagerTests {
    private let container = Store.makeContainer(inMemory: true)
    private let tokyo = TimeZone(identifier: "Asia/Tokyo")!
    private let mac = "MAC-UUID"

    @Test func theMacIsAddedOnlyOnce() throws {
        let manager = DeviceManager(context: ModelContext(container), dayTimeZone: tokyo)
        manager.addMac(mac)
        manager.handle(mac, .success(.dummy(at: .now)))
        let addedAt = try ModelContext(container).fetch(FetchDescriptor<Device>()).first?.addedAt
        // The next launch, with a context of its own.
        let context = ModelContext(container)
        DeviceManager(context: context, dayTimeZone: tokyo).addMac(mac)
        let devices = try context.fetch(FetchDescriptor<Device>())
        #expect(devices.map(\.udid) == [mac])
        #expect(devices.first?.addedAt == addedAt)
        #expect(devices.first?.history.count == 1)
    }

    @Test func aFailureKeepsTheValuesAndShowsTheWarningUntilTheNextSuccess() {
        let manager = DeviceManager(context: ModelContext(container), dayTimeZone: tokyo)
        manager.addMac(mac)
        let failure = FetchError(reason: .failed, code: "CycleCount")
        manager.handle(mac, .failure(failure))
        #expect(manager.statuses[mac]?.reading == nil)
        #expect(manager.statuses[mac]?.warning == failure)
        manager.handle(mac, .success(.dummy(at: .now, cycleCount: 455)))
        manager.handle(mac, .failure(failure))
        #expect(manager.statuses[mac]?.reading?.cycleCount == 455)
        #expect(manager.statuses[mac]?.warning == failure)
        #expect(manager.currentMacReading == nil)  // the menu bar and the popover show dashes
        manager.handle(mac, .success(.dummy(at: .now, cycleCount: 456)))
        #expect(manager.statuses[mac]?.reading?.cycleCount == 456)
        #expect(manager.statuses[mac]?.warning == nil)
        #expect(manager.currentMacReading?.cycleCount == 456)
    }
}
