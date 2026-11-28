import Foundation

extension Decimal {
    /// One decimal place, rounded half up like the daily average temperature: 30.15 becomes 30.2.
    var oneDecimal: String {
        formatted(.number.precision(.fractionLength(1)).rounded(rule: .toNearestOrAwayFromZero))
    }

    /// One decimal place with + or − (U+2212) in front, as in +5.8 and −0.2; 0.0 when it rounds to zero.
    var signedOneDecimal: String {
        let text = magnitude.oneDecimal
        guard text != Decimal.zero.oneDecimal else { return text }
        return (self > 0 ? "+" : "−") + text
    }
}
