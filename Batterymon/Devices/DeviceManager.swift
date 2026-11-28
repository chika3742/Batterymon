import Foundation
import Observation
import os
import SwiftData

/// What the screens show for each device, in memory only: the last successful reading, whose timestamp gives the
/// age of the values, and the warning since the last failed fetch. The app makes one and hands it to the views,
/// so previews can pass their own.
@Observable final class DeviceManager {
    struct Status {
        var reading: BatteryReading?
        var warning: FetchError?
    }

    private(set) var statuses: [DeviceID: Status] = [:]
    private(set) var macID: DeviceID?
    @ObservationIgnored private let recorder: HistoryRecorder
    @ObservationIgnored private var rows: [DeviceID: Device] = [:]

    init(context: ModelContext, dayTimeZone: TimeZone) {
        recorder = HistoryRecorder(context: context, dayTimeZone: dayTimeZone)
    }

    /// Finds the Mac's row, or adds it at first launch. A second row with the same udid would replace the first
    /// through @Attribute(.unique), addedAt included.
    func addMac(_ id: DeviceID) {
        macID = id
        let context = recorder.context
        do {
            if let row = try context.fetch(FetchDescriptor<Device>(predicate: #Predicate { $0.udid == id })).first {
                rows[id] = row
                return
            }
            let row = Device(udid: id, kind: .mac, name: nil, addedAt: .now)
            context.insert(row)
            try context.save()
            rows[id] = row
        } catch {
            context.rollback()
            let error = error as NSError
            Logger.store.error("Adding the Mac failed: \(error.domain, privacy: .public) \(error.code, privacy: .public)")
        }
    }

    /// The Mac's values for the menu bar and the popover: nil before the first success and while fetches fail,
    /// which both show as dashes there. The sidebar and the detail area keep the last values instead.
    var currentMacReading: BatteryReading? {
        guard let macID, let status = statuses[macID], status.warning == nil else { return nil }
        return status.reading
    }

    /// A success replaces the values and clears the warning; a failure keeps the values and sets the warning.
    func handle(_ id: DeviceID, _ result: Result<BatteryReading, FetchError>) {
        switch result {
        case .success(let reading):
            statuses[id] = Status(reading: reading, warning: nil)
            if let row = rows[id] { recorder.record(reading, of: row) }
        case .failure(let error):
            statuses[id, default: Status()].warning = error
        }
    }
}
