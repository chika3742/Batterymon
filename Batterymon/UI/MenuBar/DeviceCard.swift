import SwiftUI

/// One device in the popover: battery level and max capacity as bars with their numbers, then cycle count and
/// temperature. Every value is a dash without a reading.
struct DeviceCard: View {
    let reading: BatteryReading?
    @AppStorage(.maxCapacityDefinition) private var definition: MaxCapacityDefinition

    var body: some View {
        let health = reading?.health(definition)
        VStack(alignment: .leading, spacing: 8) {
            meter("残量", value: reading.map { Double($0.level) }, color: reading?.levelColor) {
                reading.map { Text("\($0.level)%") }
            }
            meter("最大容量", value: health, color: reading?.healthColor(definition)) {
                health.map { Text("\(Decimal($0).oneDecimal)%") }
            }
            HStack {
                title("サイクル")
                valueText(reading.map { Text("\($0.cycleCount)回") })
                Spacer()
                title("温度")
                valueText(reading.map { Text("\((Decimal($0.temperature) / 100).oneDecimal) °C") })
            }
        }
    }

    private func meter(_ title: LocalizedStringKey, value: Double?, color: Color?, text: () -> Text?) -> some View {
        VStack(spacing: 3) {
            HStack {
                self.title(title)
                Spacer()
                valueText(text())
            }
            CapacityBar(total: 100, layers: value.map { [.init(value: $0, color: color ?? .clear)] } ?? [])
                .accessibilityLabel(Text(title))
        }
    }

    /// A little lighter than the values; the secondary color was too faint to read.
    private func title(_ key: LocalizedStringKey) -> some View {
        Text(key).foregroundStyle(.primary.opacity(0.85))
    }

    private func valueText(_ text: Text?) -> some View {
        (text ?? Text(verbatim: "–")).monospacedDigit()
    }
}
