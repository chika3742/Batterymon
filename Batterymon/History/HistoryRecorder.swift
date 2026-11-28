import Foundation
import os
import SwiftData

/// Keeps one history record per device and day, overwritten by every reading, and turns each finished day's
/// temperature samples into that record's min, max and average.
struct HistoryRecorder {
    let context: ModelContext
    private let dayTimeZone: TimeZone
    private let calendar: Calendar

    init(context: ModelContext, dayTimeZone: TimeZone) {
        self.context = context
        self.dayTimeZone = dayTimeZone
        // Gregorian like the day strings, so that a day's end matches its "yyyy-MM-dd".
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = dayTimeZone
        self.calendar = calendar
    }

    func record(_ reading: BatteryReading, of device: Device) {
        context.insert(HistoryRecord(
            device: device, day: reading.timestamp.day(in: dayTimeZone), timestamp: reading.timestamp,
            cycleCount: reading.cycleCount, designCapacity: reading.designCapacity,
            rawMaxCapacity: reading.rawMaxCapacity, nominalMaxCapacity: reading.nominalMaxCapacity,
            batterySerial: reading.batterySerial, osVersion: reading.osVersion, osBuild: reading.osBuild))
        context.insert(TemperatureSample(device: device, timestamp: reading.timestamp, temperature: reading.temperature))
        do {
            try finishDays(of: device, before: calendar.startOfDay(for: reading.timestamp))
            try context.save()
        } catch {
            // Undone, so that the next reading inserts its record and finishes the same days again.
            context.rollback()
            let error = error as NSError
            Logger.store.error("Recording a reading failed: \(error.domain, privacy: .public) \(error.code, privacy: .public)")
        }
    }

    /// Every earlier day that still has samples: one at the first reading after midnight, several after days off.
    private func finishDays(of device: Device, before today: Date) throws {
        let udid = device.udid
        let samples = try context.fetch(FetchDescriptor<TemperatureSample>(
            predicate: #Predicate { $0.device?.udid == udid && $0.timestamp < today },
            sortBy: [SortDescriptor(\.timestamp)]))
        for (day, samples) in Dictionary(grouping: samples, by: { $0.timestamp.day(in: dayTimeZone) }) {
            let record = try context.fetch(FetchDescriptor<HistoryRecord>(
                predicate: #Predicate { $0.device?.udid == udid && $0.day == day })).first
            let dayEnd = calendar.dateInterval(of: .day, for: samples[0].timestamp)!.end
            if let record,
               let temperature = DailyTemperature(samples.map { ($0.timestamp, $0.temperature) }, dayEnd: dayEnd) {
                record.temperatureMin = temperature.minimum
                record.temperatureMax = temperature.maximum
                record.temperatureAverage = temperature.average
            }
            samples.forEach(context.delete)
        }
    }
}
