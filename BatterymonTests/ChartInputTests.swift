import Foundation
import Testing
@testable import Batterymon

struct ChartInputTests {
    private let ja = Locale(identifier: "ja")

    private func record(
        _ day: String, serial: String = "A", cycles: Int = 100, nominal: Int = 4500, raw: Int = 4400,
        temperature: (Int, Int, Int)? = nil
    ) -> ChartInput.Record {
        ChartInput.Record(
            day: day, serial: serial, cycleCount: cycles, designCapacity: 5000, nominalMaxCapacity: nominal,
            rawMaxCapacity: raw, temperature: temperature.map { (min: $0.0, avg: $0.1, max: $0.2) })
    }

    private func midnight(_ year: Int, _ month: Int, _ day: Int) -> Double {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        return calendar.date(from: DateComponents(year: year, month: month, day: day))!.timeIntervalSince1970 * 1000
    }

    @Test func thePeriodEndsTodayAndLeavesOutOlderRecords() {
        let records = [record("2026-10-28"), record("2026-10-29"), record("2026-11-29")]
        let input = ChartInput(records: records, range: .oneMonth, keys: [.cycles], definition: .nominal,
                               today: "2026-11-29", locale: ja)
        #expect(input.xMin == midnight(2026, 10, 29))
        #expect(input.xMax == midnight(2026, 11, 29))
        #expect(input.series[0].batteries?.flatMap { $0 }.map(\.x) == [midnight(2026, 10, 29), midnight(2026, 11, 29)])
    }

    @Test func allStartsAtTheFirstRecordOrToday() {
        let all = ChartInput(records: [record("2025-02-03")], range: .all, keys: [.cycles], definition: .nominal,
                             today: "2026-11-29", locale: ja)
        #expect(all.xMin == midnight(2025, 2, 3))
        let none = ChartInput(records: [], range: .all, keys: [.cycles], definition: .nominal,
                              today: "2026-11-29", locale: ja)
        #expect(none.xMin == midnight(2026, 11, 29))
    }

    @Test func aNewSerialStartsANewBattery() {
        let records = [record("2026-11-20"), record("2026-11-21"), record("2026-11-22", serial: "B")]
        let input = ChartInput(records: records, range: .oneMonth, keys: [.cycles], definition: .nominal,
                               today: "2026-11-29", locale: ja)
        #expect(input.series[0].batteries?.map(\.count) == [2, 1])
    }

    @Test func seriesAreInOrderWithTheirBoundsAndTexts() throws {
        let records = [
            record("2026-11-27", cycles: 455, nominal: 4615, raw: 2400, temperature: (2410, 2700, 3120)),
            record("2026-11-28", cycles: 456, nominal: 4600, raw: 2390, temperature: (850, 2000, 5260)),
        ]
        let input = ChartInput(records: records, range: .oneMonth, keys: [.temperature, .health, .cycles],
                               definition: .raw, today: "2026-11-29", locale: ja)
        #expect(input.series.map(\.key) == [.health, .cycles, .temperature])
        let health = input.series[0]
        #expect(health.yMin == 47)  // ⌊47.8⌋, below 50
        #expect(health.yMax == 100)
        let point = try #require(health.batteries?.first?.first)
        #expect(point.title == "2026年11月27日")
        #expect(point.text == "最大容量 48.0%")
        let cycles = input.series[1]
        #expect(cycles.yMin == nil && cycles.yMax == nil)
        #expect(cycles.batteries?.first?.first?.text == "サイクル数 455回")
        let temperature = input.series[2]
        #expect(temperature.yMin == 8)  // ⌊8.5⌋
        #expect(temperature.yMax == 53)  // ⌈52.6⌉
        #expect(temperature.days?.first?.text == "温度 24.1〜31.2 ℃（平均 27.0 ℃）")
    }

    @Test func boundsStayAt50To100And10To50() {
        let records = [record("2026-11-28", nominal: 4600, temperature: (2000, 2500, 3000))]
        let input = ChartInput(records: records, range: .oneMonth, keys: [.health, .temperature], definition: .nominal,
                               today: "2026-11-29", locale: ja)
        #expect(input.series.map(\.yMin) == [50, 10])
        #expect(input.series.map(\.yMax) == [100, 50])
    }

    @Test func todaysRecordHasNoTemperatureYet() {
        let records = [record("2026-11-28", temperature: (2000, 2500, 3000)), record("2026-11-29")]
        let input = ChartInput(records: records, range: .oneMonth, keys: [.temperature], definition: .nominal,
                               today: "2026-11-29", locale: ja)
        #expect(input.series[0].days?.map(\.x) == [midnight(2026, 11, 28)])
    }

    @Test func atMostTwoSeriesAndNeverNone() {
        #expect(isSeriesToggleEnabled(.temperature, checked: [.health, .cycles]) == false)
        #expect(isSeriesToggleEnabled(.health, checked: [.health, .cycles]))
        #expect(isSeriesToggleEnabled(.health, checked: [.health]) == false)
        #expect(isSeriesToggleEnabled(.cycles, checked: [.health]))
    }
}
