import Foundation
import SwiftData
import Testing
@testable import Batterymon

struct HistoryRecorderTests {
    private let container = Store.makeContainer(inMemory: true)
    private let context: ModelContext
    private let device = Device(udid: "MAC-UUID", kind: .mac, name: nil, addedAt: .distantPast)
    private let recorder: HistoryRecorder

    init() {
        context = ModelContext(container)
        context.insert(device)
        recorder = HistoryRecorder(context: context, dayTimeZone: TimeZone(identifier: "Asia/Tokyo")!)
    }

    /// A time in Tokyo, such as "2026-11-28 23:50".
    private func at(_ time: String) -> Date {
        try! Date(time.replacing(" ", with: "T") + ":00+09:00", strategy: .iso8601)
    }

    private func record(_ time: String, temperature: Int, cycleCount: Int = 455) {
        recorder.record(.dummy(at: at(time), temperature: temperature, cycleCount: cycleCount), of: device)
    }

    private func records() throws -> [HistoryRecord] {
        try context.fetch(FetchDescriptor<HistoryRecord>(sortBy: [SortDescriptor(\.day)]))
    }

    private func sampleTimes() throws -> [Date] {
        try context.fetch(FetchDescriptor<TemperatureSample>(sortBy: [SortDescriptor(\.timestamp)])).map(\.timestamp)
    }

    @Test func theDaysRecordHoldsItsLastReadingAndEverySampleIsKept() throws {
        record("2026-11-28 10:00", temperature: 3000, cycleCount: 455)
        record("2026-11-28 10:30", temperature: 3100, cycleCount: 456)
        let records = try records()
        #expect(records.map(\.cycleCount) == [456])
        #expect(records.first?.timestamp == at("2026-11-28 10:30"))
        #expect(records.first?.temperatureAverage == nil)
        #expect(try sampleTimes() == [at("2026-11-28 10:00"), at("2026-11-28 10:30")])
    }

    @Test func theNextDaysFirstReadingFinishesTheDay() throws {
        record("2026-11-28 23:00", temperature: 3000)
        record("2026-11-28 23:50", temperature: 2000)  // counts until midnight in Tokyo: 10 min
        record("2026-11-29 00:10", temperature: 2500)  // still 11-28 in UTC
        let records = try records()
        #expect(records.map(\.day) == ["2026-11-28", "2026-11-29"])
        #expect(records.first?.temperatureMin == 2000)
        #expect(records.first?.temperatureMax == 3000)
        #expect(records.first?.temperatureAverage == 2830)  // (3000 × 50 + 2000 × 10) / 60 = 2833.3
        #expect(records.last?.temperatureAverage == nil)
        #expect(try sampleTimes() == [at("2026-11-29 00:10")])
    }

    @Test func everyFinishedDayIsDoneAtOnce() throws {
        for (day, temperature) in [("2026-11-26", 3000), ("2026-11-27", 2000)] {
            let reading = BatteryReading.dummy(at: at("\(day) 12:00"))
            context.insert(HistoryRecord(
                device: device, day: day, timestamp: reading.timestamp, cycleCount: reading.cycleCount,
                designCapacity: reading.designCapacity, rawMaxCapacity: reading.rawMaxCapacity,
                nominalMaxCapacity: reading.nominalMaxCapacity, batterySerial: reading.batterySerial,
                osVersion: reading.osVersion, osBuild: reading.osBuild))
            context.insert(TemperatureSample(device: device, timestamp: reading.timestamp, temperature: temperature))
        }
        record("2026-11-30 12:00", temperature: 2500)  // after two days off
        #expect(try records().map(\.temperatureAverage) == [3000, 2000, nil])
        #expect(try sampleTimes() == [at("2026-11-30 12:00")])
    }

    @Test func theSamplesOfADayWithoutARecordAreDropped() throws {
        context.insert(TemperatureSample(device: device, timestamp: at("2026-11-27 12:00"), temperature: 3000))
        record("2026-11-28 09:00", temperature: 2500)
        #expect(try records().map(\.day) == ["2026-11-28"])
        #expect(try sampleTimes() == [at("2026-11-28 09:00")])
    }

    @Test func anotherDevicesSamplesAreLeftAlone() throws {
        let phone = Device(udid: "UDID-A", kind: .iPhone, name: "iPhone", addedAt: .distantPast)
        context.insert(phone)
        context.insert(TemperatureSample(device: phone, timestamp: at("2026-11-27 12:00"), temperature: 3000))
        record("2026-11-28 09:00", temperature: 2500)
        #expect(try sampleTimes() == [at("2026-11-27 12:00"), at("2026-11-28 09:00")])
    }
}
