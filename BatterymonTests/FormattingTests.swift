import Foundation
import Testing
@testable import Batterymon

struct FormattingTests {
    @Test func oneDecimalRoundsHalfUp() {
        #expect((Decimal(3015) / 100).oneDecimal == "30.2")
        #expect((Decimal(3014) / 100).oneDecimal == "30.1")
    }

    @Test func signedOneDecimalShowsTheSignUnlessItRoundsToZero() {
        #expect((Decimal(5800) / 1000).signedOneDecimal == "+5.8")
        #expect((Decimal(-200) / 1000).signedOneDecimal == "−0.2")
        #expect((Decimal(-40) / 1000).signedOneDecimal == "0.0")
        #expect(Decimal.zero.signedOneDecimal == "0.0")
    }

    @Test func ageIsUnderAMinuteMinutesOrOverAnHour() {
        let fetched = Date(timeIntervalSince1970: 0)
        #expect(ageText(since: fetched, now: fetched.addingTimeInterval(59)) == "1分未満")
        #expect(ageText(since: fetched, now: fetched.addingTimeInterval(60)) == "1分前")
        #expect(ageText(since: fetched, now: fetched.addingTimeInterval(3599)) == "59分前")
        #expect(ageText(since: fetched, now: fetched.addingTimeInterval(3600)) == "1時間以上")
    }
}
