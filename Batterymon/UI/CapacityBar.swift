import SwiftUI

/// A bar whose full length is `total`, with layers drawn from the left, each over the one before it. Each layer's
/// right end casts a small shadow onto what lies behind it.
struct CapacityBar: View {
    struct Layer {
        let value: Double
        let color: Color
    }

    let total: Double
    let layers: [Layer]
    var height = 8.0

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Rectangle().fill(.quaternary)
                ForEach(layers.indices, id: \.self) { index in
                    Rectangle()
                        .fill(layers[index].color)
                        .frame(width: geometry.size.width * fraction(layers[index].value))
                        .shadow(color: .black.opacity(0.4), radius: 1.5, x: 1)
                }
            }
        }
        .frame(height: height)
        .clipShape(.rect(cornerRadius: height / 2.5))
    }

    private func fraction(_ value: Double) -> Double {
        total > 0 ? min(max(value / total, 0), 1) : 0
    }
}

extension DeviceValues {
    /// Green, or red at 20% or less.
    var levelColor: Color {
        (level ?? 100) <= 20 ? .red : .green
    }

    /// Blue, or orange at 80% or less as shown, to one decimal place, so that 80.0% is orange.
    func healthColor(_ definition: MaxCapacityDefinition) -> Color {
        let isLow = health(definition).map { ($0 * 10).rounded(.toNearestOrAwayFromZero) <= 800 } ?? false
        return isLow ? .orange : .blue
    }
}
