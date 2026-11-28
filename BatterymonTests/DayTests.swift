import Foundation
import Testing
@testable import Batterymon

struct DayTests {
    @Test func dayFollowsTheGivenTimeZone() throws {
        let moment = try Date("2026-11-27T15:30:00Z", strategy: .iso8601)
        #expect(moment.day(in: try #require(TimeZone(identifier: "Asia/Tokyo"))) == "2026-11-28")
        #expect(moment.day(in: try #require(TimeZone(identifier: "UTC"))) == "2026-11-27")
        #expect(moment.day(in: try #require(TimeZone(identifier: "America/Los_Angeles"))) == "2026-11-27")
    }

    @Test func monthAndDayHaveTwoDigits() throws {
        let moment = try Date("2026-01-05T00:00:00+09:00", strategy: .iso8601)
        #expect(moment.day(in: try #require(TimeZone(identifier: "Asia/Tokyo"))) == "2026-01-05")
    }
}
