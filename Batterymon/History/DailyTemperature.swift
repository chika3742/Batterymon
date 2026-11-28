import Foundation

/// One day's battery temperature, in 1/100 °C, from that day's samples.
nonisolated struct DailyTemperature {
    let minimum: Int
    let maximum: Int
    /// Time-weighted, and rounded half up to 0.1 °C: 2534.7 becomes 2530.
    let average: Int

    /// Each sample counts for the time until the next one, and the last for the time until `dayEnd`, at most 60 min
    /// each. The samples are in time order and all fall on the day that ends at `dayEnd`. Nil when there are none.
    init?(_ samples: [(timestamp: Date, temperature: Int)], dayEnd: Date) {
        let ends = samples.dropFirst().map(\.timestamp) + [dayEnd]
        var totalWeight = 0.0, weightedSum = 0.0
        for (sample, end) in zip(samples, ends) {
            let weight = min(end.timeIntervalSince(sample.timestamp), 3600)
            totalWeight += weight
            weightedSum += weight * Double(sample.temperature)
        }
        guard totalWeight > 0 else { return nil }
        minimum = samples.map(\.temperature).min()!
        maximum = samples.map(\.temperature).max()!
        average = Int((weightedSum / totalWeight / 10 + 0.5).rounded(.down)) * 10
    }
}
