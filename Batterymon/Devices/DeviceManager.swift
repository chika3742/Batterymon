import Foundation
import Observation
import os
import SwiftData
import SwiftUI  // MutableCollection.move(fromOffsets:toOffset:)

/// The device list and what the screens show for each device. The rows and the blacklist live in SwiftData; which
/// devices usbmuxd lists, the last successful reading and the warning since the last failed fetch are kept in memory.
/// The app makes one and hands it to the views, so previews can pass their own.
@Observable final class DeviceManager {
    struct Status {
        var reading: BatteryReading?
        var warning: FetchError?
    }

    private(set) var statuses: [DeviceID: Status] = [:]
    private(set) var macID: DeviceID?
    /// Every device row, the Mac's included.
    private(set) var rows: [DeviceID: Device] = [:]
    /// What usbmuxd lists now, added or not. An iPhone or iPad is online while it is listed.
    private(set) var listed: Set<DeviceID> = []
    /// When each iPhone or iPad last left the list; one not listed since launch has none.
    private var unlistedAt: [DeviceID: Date] = [:]
    private(set) var blacklist: Set<DeviceID> = []
    /// The names of listed blacklisted devices, for re-adding them in Settings.
    private(set) var liveNames: [DeviceID: String] = [:]
    /// Tells the refresh controller to stop or start fetching a device.
    @ObservationIgnored var onBlacklistChange: (DeviceID, _ blacklisted: Bool) -> Void = { _, _ in }
    /// For a device not read since launch: its latest history record.
    @ObservationIgnored private var latestRecords: [DeviceID: HistoryRecord] = [:]
    @ObservationIgnored private let recorder: HistoryRecorder

    private var context: ModelContext { recorder.context }

    init(context: ModelContext, dayTimeZone: TimeZone) {
        recorder = HistoryRecorder(context: context, dayTimeZone: dayTimeZone)
        do {
            for row in try context.fetch(FetchDescriptor<Device>()) {
                rows[row.udid] = row
                let id = row.udid
                var latest = FetchDescriptor<HistoryRecord>(
                    predicate: #Predicate { $0.device?.udid == id }, sortBy: [SortDescriptor(\.timestamp, order: .reverse)])
                latest.fetchLimit = 1
                latestRecords[id] = try context.fetch(latest).first
            }
            blacklist = Set(try context.fetch(FetchDescriptor<BlacklistedDevice>()).map(\.udid))
        } catch {
            log("Loading the devices", error)
        }
    }

    /// Finds the Mac's row, or adds it at first launch. A second row with the same udid would replace the first
    /// through @Attribute(.unique), addedAt included.
    func addMac(_ id: DeviceID) {
        macID = id
        guard rows[id] == nil else { return }
        let row = Device(udid: id, kind: .mac, name: nil, addedAt: .now)
        context.insert(row)
        if save("Adding the Mac") { rows[id] = row }
    }

    /// Adds an iPhone or iPad, or updates its name. A blacklisted one is never added.
    func addDevice(_ id: DeviceID, kind: DeviceKind, name: String) {
        guard !blacklist.contains(id) else { return }
        guard rows[id] == nil else { return rename(id, name) }
        let row = Device(udid: id, kind: kind, name: name, addedAt: .now)
        row.position = (externalDevices.last?.position ?? -1) + 1
        context.insert(row)
        if save("Adding a device") { rows[id] = row }
    }

    func rename(_ id: DeviceID, _ name: String) {
        guard let row = rows[id], row.name != name else { return }
        row.name = name
        save("Renaming a device")
    }

    /// Deletes an iPhone or iPad with its history, and blacklists it.
    func delete(_ id: DeviceID) {
        guard let row = rows[id], row.kind != .mac else { return }
        context.delete(row)
        context.insert(BlacklistedDevice(udid: id, blacklistedAt: .now))
        guard save("Deleting a device") else { return }
        if listed.contains(id) { liveNames[id] = row.name }
        rows[id] = nil
        statuses[id] = nil
        latestRecords[id] = nil
        blacklist.insert(id)
        onBlacklistChange(id, true)
    }

    func removeFromBlacklist(_ id: DeviceID) {
        do {
            for row in try context.fetch(FetchDescriptor<BlacklistedDevice>(predicate: #Predicate { $0.udid == id })) {
                context.delete(row)
            }
        } catch {
            return log("Reading the blacklist", error)
        }
        guard save("Re-adding a device") else { return }
        blacklist.remove(id)
        liveNames[id] = nil
        onBlacklistChange(id, false)
    }

    func setLiveName(_ id: DeviceID, _ name: String) {
        liveNames[id] = name
    }

    /// Blacklisted devices that are listed now, for Settings.
    var connectedBlacklist: [DeviceID] {
        listed.intersection(blacklist).sorted { (liveNames[$0] ?? "").localizedStandardCompare(liveNames[$1] ?? "") == .orderedAscending }
    }

    /// Going offline clears the warning.
    func setListed(_ id: DeviceID, _ isListed: Bool) {
        if isListed {
            listed.insert(id)
        } else {
            listed.remove(id)
            unlistedAt[id] = .now
            statuses[id]?.warning = nil
            liveNames[id] = nil
        }
    }

    func isOnline(_ id: DeviceID) -> Bool {
        listed.contains(id)
    }

    /// Whether the offline icon shows: unlisted since launch, or for 10 min. usbmuxd drops a device on Wi-Fi for
    /// short spells, which the icon does not follow.
    func showsOffline(_ id: DeviceID, at now: Date) -> Bool {
        guard !isOnline(id) else { return false }
        guard let since = unlistedAt[id] else { return true }
        return now.timeIntervalSince(since) >= 600
    }

    /// iPhones and iPads as the screens list them: in the order set in the sidebar, a new one last.
    var externalDevices: [Device] {
        rows.values.filter { $0.kind != .mac }.sorted { ($0.position, $0.addedAt) < ($1.position, $1.addedAt) }
    }

    /// Moves iPhones and iPads as the sidebar's onMove reports it.
    func moveDevices(from source: IndexSet, to destination: Int) {
        var devices = externalDevices
        devices.move(fromOffsets: source, toOffset: destination)
        for (position, device) in devices.enumerated() { device.position = position }
        save("Moving a device")
    }

    /// The values to show: the last reading or, for a device not read since launch, its latest history record.
    func values(_ id: DeviceID) -> DeviceValues? {
        statuses[id]?.reading.map(DeviceValues.init) ?? latestRecords[id].map(DeviceValues.init)
    }

    /// The Mac's values for the menu bar and the popover: nil before the first success and while fetches fail,
    /// which both show as dashes there. The sidebar and the detail area keep the last values instead.
    var currentMacReading: BatteryReading? {
        guard let macID, let status = statuses[macID], status.warning == nil else { return nil }
        return status.reading
    }

    /// Whether a reload is worth it: some iPhone or iPad is online, and the oldest of their last successful fetches
    /// is at least 1 min old.
    func canReload(at now: Date) -> Bool {
        let online = externalDevices.filter { isOnline($0.udid) }
        guard !online.isEmpty else { return false }
        let oldest = online.map { statuses[$0.udid]?.reading?.timestamp ?? .distantPast }.min()!
        return now.timeIntervalSince(oldest) >= 60
    }

    /// A success replaces the values and clears the warning; a failure keeps the values and sets the warning.
    /// A result for a deleted device is dropped.
    func handle(_ id: DeviceID, _ result: Result<BatteryReading, FetchError>) {
        guard id == macID || rows[id] != nil else { return }
        switch result {
        case .success(let reading):
            statuses[id] = Status(reading: reading, warning: nil)
            if let row = rows[id] { recorder.record(reading, of: row) }
        case .failure(let error):
            statuses[id, default: Status()].warning = error
        }
    }

    @discardableResult
    private func save(_ action: String) -> Bool {
        do {
            try context.save()
            return true
        } catch {
            context.rollback()
            log(action, error)
            return false
        }
    }

    private func log(_ action: String, _ error: any Error) {
        let error = error as NSError
        Logger.store.error("\(action, privacy: .public) failed: \(error.domain, privacy: .public) \(error.code, privacy: .public)")
    }
}
