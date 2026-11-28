import Foundation

extension Date {
    /// The history day this moment falls on, as "yyyy-MM-dd" in the given time zone (the one saved at first launch).
    nonisolated func day(in timeZone: TimeZone) -> String {
        formatted(Date.ISO8601FormatStyle(timeZone: timeZone).year().month().day())
    }
}
