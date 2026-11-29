import Foundation

/// What charts.js draws, as JSON (Charts/src/charts.ts mirrors it). Swift computes and formats every value and text.
nonisolated struct ChartInput: Encodable, Equatable {
    enum Key: String, Encodable, CaseIterable {
        case health, cycles, temperature
    }

    struct Series: Encodable, Equatable {
        let key: Key
        let label: String
        let unit: String
        var yMin: Double?
        var yMax: Double?
        var batteries: [[Point]]?
        var days: [TempDay]?
    }

    struct Point: Encodable, Equatable {
        let x: Double  // epoch ms
        let y: Double
        let title: String
        let text: String
    }

    struct TempDay: Encodable, Equatable {
        let x: Double
        let min: Double
        let avg: Double
        let max: Double
        let title: String
        let text: String
    }

    let locale: String
    let xMin: Double  // the period's first day, local 0:00, epoch ms
    let xMax: Double  // today
    let series: [Series]

    /// One record's values, so that the input can be built off the store.
    struct Record {
        let day: String  // yyyy-MM-dd
        let serial: String
        let cycleCount: Int
        let designCapacity: Int
        let nominalMaxCapacity: Int
        let rawMaxCapacity: Int
        let temperature: (min: Int, avg: Int, max: Int)?  // 1/100 °C, nil until the day is finished
    }

    /// `records` in day order; `today` is today's day in the dayTimeZone. Days become local midnights, because the
    /// page formats dates in the system time zone. `keys` are the checked series.
    init(
        records: [Record], range: ChartRange, keys: Set<Key>, definition: MaxCapacityDefinition, today: String,
        locale: Locale
    ) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let midnight = { (day: String) -> Date in
            let parts = day.split(separator: "-").compactMap { Int($0) }
            return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))!
        }
        let end = midnight(today)
        let start: Date = switch range {
        case .oneMonth: calendar.date(byAdding: .month, value: -1, to: end)!
        case .threeMonths: calendar.date(byAdding: .month, value: -3, to: end)!
        case .oneYear: calendar.date(byAdding: .year, value: -1, to: end)!
        case .all: records.first.map { midnight($0.day) } ?? end
        }
        let shown = records.filter { midnight($0.day) >= start }
        let titleStyle = Date.FormatStyle(date: .long, time: .omitted, locale: locale, calendar: calendar, timeZone: .current)

        func points(_ value: (Record) -> Double, _ text: (Double) -> String) -> [[Point]] {
            var batteries: [[Point]] = []
            var serial: String?
            for record in shown {
                let date = midnight(record.day)
                let point = Point(x: date.epochMilliseconds, y: value(record), title: date.formatted(titleStyle),
                                  text: text(value(record)))
                if record.serial != serial { batteries.append([]) }
                serial = record.serial
                batteries[batteries.count - 1].append(point)
            }
            return batteries
        }

        var series: [Series] = []
        if keys.contains(.health) {
            let health = { (r: Record) in
                Double(definition == .nominal ? r.nominalMaxCapacity : r.rawMaxCapacity) / Double(r.designCapacity) * 100
            }
            let values = shown.filter { $0.designCapacity > 0 }
            let label = String(localized: "最大容量")
            var s = Series(key: .health, label: label, unit: "%")
            s.batteries = points(health, { String(localized: "最大容量 \(Decimal($0).oneDecimal)%") })
            s.yMin = min(50, values.map(health).min().map { $0.rounded(.down) } ?? 50)
            s.yMax = max(100, values.map(health).max().map { $0.rounded(.up) } ?? 100)
            series.append(s)
        }
        if keys.contains(.cycles) {
            var s = Series(key: .cycles, label: String(localized: "サイクル数"), unit: String(localized: "回"))
            s.batteries = points({ Double($0.cycleCount) }, { String(localized: "サイクル数 \(Int($0))回") })
            series.append(s)
        }
        if keys.contains(.temperature) {
            let days = shown.compactMap { record -> TempDay? in
                guard let t = record.temperature else { return nil }
                let date = midnight(record.day)
                let c = { (value: Int) in (Decimal(value) / 100).oneDecimal }
                return TempDay(
                    x: date.epochMilliseconds, min: Double(t.min) / 100, avg: Double(t.avg) / 100,
                    max: Double(t.max) / 100, title: date.formatted(titleStyle),
                    text: String(localized: "温度 \(c(t.min))〜\(c(t.max)) ℃（平均 \(c(t.avg)) ℃）"))
            }
            var s = Series(key: .temperature, label: String(localized: "温度"), unit: "℃")
            s.days = days
            s.yMin = min(10, days.map(\.min).min().map { $0.rounded(.down) } ?? 10)
            s.yMax = max(50, days.map(\.max).max().map { $0.rounded(.up) } ?? 50)
            series.append(s)
        }

        self.locale = locale.identifier
        xMin = start.epochMilliseconds
        xMax = end.epochMilliseconds
        self.series = series
    }
}

extension ChartInput.Record {
    @MainActor init(_ record: HistoryRecord) {
        let temperature = record.temperatureMin.flatMap { min in
            record.temperatureAverage.flatMap { avg in record.temperatureMax.map { (min: min, avg: avg, max: $0) } }
        }
        self.init(
            day: record.day, serial: record.batterySerial, cycleCount: record.cycleCount,
            designCapacity: record.designCapacity, nominalMaxCapacity: record.nominalMaxCapacity,
            rawMaxCapacity: record.rawMaxCapacity, temperature: temperature)
    }
}

/// The series checkboxes: at most two are checked; while two are, the third is disabled, and the last checked one
/// cannot be unchecked.
nonisolated func isSeriesToggleEnabled(_ key: ChartInput.Key, checked: Set<ChartInput.Key>) -> Bool {
    checked.contains(key) ? checked.count > 1 : checked.count < 2
}

private extension Date {
    nonisolated var epochMilliseconds: Double {
        (timeIntervalSince1970 * 1000).rounded()
    }
}
