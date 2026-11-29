import Foundation

/// The age of a device's values: 1分未満, x分前 or 1時間以上.
func ageText(since timestamp: Date, now: Date) -> String {
    let minutes = Int(now.timeIntervalSince(timestamp) / 60)
    return switch minutes {
    case ..<1: String(localized: "1分未満")
    case ..<60: String(localized: "\(minutes)分前")
    default: String(localized: "1時間以上")
    }
}

extension Decimal {
    /// One decimal place, rounded half up like the daily average temperature: 30.15 becomes 30.2.
    nonisolated var oneDecimal: String {
        formatted(.number.precision(.fractionLength(1)).rounded(rule: .toNearestOrAwayFromZero))
    }

    /// One decimal place with + or − (U+2212) in front, as in +5.8 and −0.2; 0.0 when it rounds to zero.
    nonisolated var signedOneDecimal: String {
        let text = magnitude.oneDecimal
        guard text != Decimal.zero.oneDecimal else { return text }
        return (self > 0 ? "+" : "−") + text
    }
}
