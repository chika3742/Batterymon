import Foundation
import Testing
@testable import Batterymon

struct DailyTemperatureTests {
    private let start = Date(timeIntervalSinceReferenceDate: 0)

    /// Samples as (seconds after the start, temperature), on a day that ends `end` seconds after the start.
    private func temperature(_ samples: [(Int, Int)], end: Int) -> DailyTemperature? {
        DailyTemperature(samples.map { (start + TimeInterval($0.0), $0.1) }, dayEnd: start + TimeInterval(end))
    }

    @Test func eachSampleCountsUntilTheNextAndTheLastUntilTheDayEnds() throws {
        let day = try #require(temperature([(0, 3000), (600, 2000)], end: 1200))
        #expect(day.minimum == 2000)
        #expect(day.maximum == 3000)
        #expect(day.average == 2500)
    }

    @Test func aLongGapCountsFor60Minutes() {
        // Weights 3600 s and 600 s: 2857.1. Uncapped, 7200 s and 600 s would give 2923.1.
        #expect(temperature([(0, 3000), (7200, 2000)], end: 7800)?.average == 2860)
    }

    @Test func theLastSampleCountsFor60MinutesAtMost() {
        // Weights 600 s and 3600 s: 2142.9. Uncapped, 600 s and 7200 s would give 2076.9.
        #expect(temperature([(0, 3000), (600, 2000)], end: 7800)?.average == 2140)
    }

    @Test func theAverageIsRoundedHalfUpToATenthOfADegree() {
        // 25.347 °C, the basic design's example.
        #expect(temperature([(0, 2530), (530, 2540)], end: 1000)?.average == 2530)
        // 25.45 °C exactly: half up, not to even.
        #expect(temperature([(0, 2540), (500, 2550)], end: 1000)?.average == 2550)
    }

    @Test func noSamplesGiveNothing() {
        #expect(temperature([], end: 1000) == nil)
    }
}
