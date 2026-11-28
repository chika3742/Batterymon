import SwiftUI

/// The detail area: the device's OS, a bar of its capacities, and its current values grouped by kind.
/// Every value is a dash without a reading. The charts go below the values.
struct DeviceDetailView: View {
    let osName: String
    let reading: BatteryReading?
    @AppStorage(.maxCapacityDefinition) private var definition: MaxCapacityDefinition
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // The name is in the window's title.
                Text(reading.map { "\(osName) \($0.osVersion)（\($0.osBuild)）" } ?? osName)
                    .foregroundStyle(.secondary)
                Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 6) {
                    // The capacities, around the bar that draws them; the bar spans the value columns.
                    row("残量", reading.map { Text("\($0.level)%") },
                        "最大容量", reading?.health(definition).map { Text("\(Decimal($0).oneDecimal)%") })
                    bar
                        .gridCellColumns(4)
                        .padding(.vertical, 4)
                    row("満充電容量", reading.map { Text("\($0.maxCapacity(definition).formatted()) mAh") },
                        "設計容量", reading.map { Text("\($0.designCapacity.formatted()) mAh") })
                    Divider().gridCellUnsizedAxes(.horizontal)
                    row("サイクル数", reading.map { Text("\($0.cycleCount)回") },
                        "温度", reading.map { Text("\((Decimal($0.temperature) / 100).oneDecimal) °C") })
                    Divider().gridCellUnsizedAxes(.horizontal)
                    row("システム電力", reading.map { Text("\((Decimal($0.systemPower) / 1000).oneDecimal) W") },
                        "バッテリー電力", reading.map { Text("\((Decimal($0.batteryPower) / 1000).signedOneDecimal) W") })
                }
                .fixedSize()
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// The design capacity as the full length, the max capacity as a lighter layer, and the charge on top of it.
    private var bar: some View {
        let layers: [CapacityBar.Layer] = reading.map { reading in
            let maxCapacity = Double(reading.maxCapacity(definition))
            return [
                .init(value: maxCapacity, color: lighter(reading.healthColor(definition))),
                .init(value: maxCapacity * Double(reading.level) / 100, color: reading.levelColor),
            ]
        } ?? []
        return CapacityBar(total: Double(reading?.designCapacity ?? 0), layers: layers, height: 14)
    }

    /// The max capacity layer: see-through over the light track, mixed with white over the dark one, where
    /// see-through looked too dark.
    private func lighter(_ color: Color) -> Color {
        colorScheme == .dark ? color.mix(with: .white, by: 0.15) : color.opacity(0.35)
    }

    private func row(_ title1: LocalizedStringKey, _ value1: Text?, _ title2: LocalizedStringKey, _ value2: Text?) -> some View {
        GridRow {
            Text(title1).foregroundStyle(.secondary)
            valueText(value1).gridColumnAlignment(.trailing)
            Text(title2).foregroundStyle(.secondary).padding(.leading, 24)
            valueText(value2).gridColumnAlignment(.trailing)
        }
    }

    private func valueText(_ text: Text?) -> some View {
        (text ?? Text(verbatim: "–")).monospacedDigit()
    }
}

#if DEBUG
#Preview {
    DeviceDetailView(osName: "macOS", reading: .preview)
        .frame(width: 640, height: 400)
}
#endif
