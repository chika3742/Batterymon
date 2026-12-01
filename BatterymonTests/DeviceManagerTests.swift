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

    @Test func aDeletedDeviceIsNotAddedAgainUntilReAdded() throws {
        let manager = DeviceManager(context: ModelContext(container), dayTimeZone: tokyo)
        var changes: [Bool] = []
        manager.onBlacklistChange = { _, blacklisted in changes.append(blacklisted) }
        manager.setListed("PHONE", true)
        manager.addDevice("PHONE", kind: .iPhone, name: "iPhone")
        manager.handle("PHONE", .success(.dummy(at: .now)))
        manager.delete("PHONE")
        #expect(manager.rows["PHONE"] == nil)
        #expect(manager.connectedBlacklist == ["PHONE"])
        #expect(manager.liveNames["PHONE"] == "iPhone")
        #expect(try ModelContext(container).fetch(FetchDescriptor<HistoryRecord>()).isEmpty)
        // Still deleted at the next launch, and a late result is dropped.
        let next = DeviceManager(context: ModelContext(container), dayTimeZone: tokyo)
        next.addDevice("PHONE", kind: .iPhone, name: "iPhone")
        next.handle("PHONE", .success(.dummy(at: .now)))
        #expect(next.rows["PHONE"] == nil)
        #expect(next.statuses["PHONE"] == nil)
        manager.removeFromBlacklist("PHONE")
        manager.addDevice("PHONE", kind: .iPhone, name: "iPhone")
        #expect(manager.rows["PHONE"] != nil)
        #expect(manager.connectedBlacklist.isEmpty)
        #expect(changes == [true, false])
    }

    @Test func anOfflineDeviceShowsItsLatestRecordAfterARestart() {
        let manager = DeviceManager(context: ModelContext(container), dayTimeZone: tokyo)
        manager.setListed("PHONE", true)
        manager.addDevice("PHONE", kind: .iPhone, name: "iPhone")
        manager.handle("PHONE", .failure(FetchError(reason: .noResponse, code: "lockdown -7")))
        manager.setListed("PHONE", false)
        #expect(manager.statuses["PHONE"]?.warning == nil)  // going offline clears it
        manager.handle("PHONE", .success(.dummy(at: .now, cycleCount: 334)))
        let values = DeviceManager(context: ModelContext(container), dayTimeZone: tokyo).values("PHONE")
        #expect(values?.cycleCount == 334)
        #expect(values?.level == nil)
        #expect(values?.temperature == nil)
    }

    @Test func iPhonesAndIPadsAreInTheOrderTheyWereAdded() {
        let manager = DeviceManager(context: ModelContext(container), dayTimeZone: tokyo)
        manager.addMac(mac)
        manager.addDevice("B", kind: .iPhone, name: "Z iPhone")
        manager.addDevice("A", kind: .iPad, name: "A iPad")
        manager.setListed("A", true)  // neither the name nor being online moves it ahead
        #expect(manager.externalDevices.map(\.udid) == ["B", "A"])
        // The next launch reads the same order from the store.
        #expect(DeviceManager(context: ModelContext(container), dayTimeZone: tokyo).externalDevices.map(\.udid) == ["B", "A"])
    }

    @Test func iPhonesAndIPadsKeepTheOrderTheyAreMovedTo() throws {
        // Rows from before the order was kept all have position 0.
        let context = ModelContext(container)
        context.insert(Device(udid: "B", kind: .iPhone, name: "B", addedAt: Date(timeIntervalSince1970: 2)))
        context.insert(Device(udid: "A", kind: .iPad, name: "A", addedAt: Date(timeIntervalSince1970: 1)))
        try context.save()
        let manager = DeviceManager(context: ModelContext(container), dayTimeZone: tokyo)
        #expect(manager.externalDevices.map(\.udid) == ["A", "B"])
        manager.addDevice("C", kind: .iPhone, name: "C")
        #expect(manager.externalDevices.map(\.udid) == ["A", "B", "C"])
        manager.moveDevices(from: [0], to: 3)  // down: onMove counts the destination before the removal
        #expect(manager.externalDevices.map(\.udid) == ["B", "C", "A"])
        manager.moveDevices(from: [2], to: 1)  // up
        #expect(manager.externalDevices.map(\.udid) == ["B", "A", "C"])
        manager.addDevice("D", kind: .iPad, name: "D")
        #expect(manager.externalDevices.map(\.udid) == ["B", "A", "C", "D"])
        // The next launch reads the same order from the store.
        #expect(DeviceManager(context: ModelContext(container), dayTimeZone: tokyo).externalDevices.map(\.udid) == ["B", "A", "C", "D"])
    }

    @Test func theOfflineIconWaits10MinForEachSpellUnlessNotListedSinceLaunch() {
        let manager = DeviceManager(context: ModelContext(container), dayTimeZone: tokyo)
        manager.addDevice("PHONE", kind: .iPhone, name: "iPhone")
        #expect(manager.showsOffline("PHONE", at: .now))
        manager.setListed("PHONE", true)
        #expect(!manager.showsOffline("PHONE", at: .now.addingTimeInterval(3600)))
        for _ in 1...2 {
            let before = Date.now
            manager.setListed("PHONE", false)
            let after = Date.now
            #expect(!manager.showsOffline("PHONE", at: before.addingTimeInterval(599)))
            #expect(manager.showsOffline("PHONE", at: after.addingTimeInterval(600)))
            manager.setListed("PHONE", true)
        }
    }

    @Test func reloadNeedsAnOnlineDeviceLastReadAMinuteAgo() {
        let manager = DeviceManager(context: ModelContext(container), dayTimeZone: tokyo)
        let now = Date.now
        manager.addMac(mac)
        manager.handle(mac, .success(.dummy(at: now.addingTimeInterval(-3600))))
        #expect(!manager.canReload(at: now))  // the Mac does not count
        manager.addDevice("PHONE", kind: .iPhone, name: "iPhone")
        manager.addDevice("PAD", kind: .iPad, name: "iPad")
        manager.handle("PHONE", .success(.dummy(at: now.addingTimeInterval(-90))))
        #expect(!manager.canReload(at: now))  // offline
        manager.setListed("PHONE", true)
        #expect(manager.canReload(at: now))
        manager.handle("PHONE", .success(.dummy(at: now.addingTimeInterval(-30))))
        #expect(!manager.canReload(at: now))
        manager.setListed("PAD", true)  // never read
        #expect(manager.canReload(at: now))
    }
}
