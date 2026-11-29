import SwiftUI

/// The detail area: the device's OS, a bar of its capacities, and its current values grouped by kind.
/// A value that is not known is a dash. The charts go below the values.
struct DeviceDetailView: View {
    let udid: DeviceID?
    let osName: String
    let values: DeviceValues?
    @AppStorage(.maxCapacityDefinition) private var definition: MaxCapacityDefinition
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // The name is in the window's title.
                Text(values?.osVersion.map { "\(osName) \($0)（\(values?.osBuild ?? "")）" } ?? osName)
                    .foregroundStyle(.secondary)
                Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 6) {
                    // The capacities, around the bar that draws them; the bar spans the value columns.
                    row("残量", values?.level.map { Text("\($0)%") },
                        "最大容量", values?.health(definition).map { Text("\(Decimal($0).oneDecimal)%") })
                    bar
                        .gridCellColumns(4)
                        .padding(.vertical, 4)
                    row("満充電容量", values.map { Text("\($0.maxCapacity(definition).formatted()) mAh") },
                        "設計容量", values.map { Text("\($0.designCapacity.formatted()) mAh") })
                    Divider().gridCellUnsizedAxes(.horizontal)
                    row("サイクル数", values.map { Text("\($0.cycleCount)回") },
                        "温度", values?.temperature.map { Text("\((Decimal($0) / 100).oneDecimal) °C") })
                    Divider().gridCellUnsizedAxes(.horizontal)
                    row("システム電力", values?.systemPower.map { Text("\((Decimal($0) / 1000).oneDecimal) W") },
                        "バッテリー電力", values?.batteryPower.map { Text("\((Decimal($0) / 1000).signedOneDecimal) W") })
                }
                .fixedSize()
                if let udid {
                    HistoryChart(udid: udid)
                        .padding(.top)
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// The design capacity as the full length, the max capacity as a lighter layer, and the charge on top of it
    /// when the battery level is known.
    private var bar: some View {
        var layers: [CapacityBar.Layer] = []
        if let values {
            let maxCapacity = Double(values.maxCapacity(definition))
            layers.append(.init(value: maxCapacity, color: lighter(values.healthColor(definition))))
            if let level = values.level {
                layers.append(.init(value: maxCapacity * Double(level) / 100, color: values.levelColor))
            }
        }
        return CapacityBar(total: Double(values?.designCapacity ?? 0), layers: layers, height: 14)
    }

    /// The max capacity layer: see-through over the light track, mixed with white over the dark one, where
    /// see-through looked too dark.
    private func lighter(_ color: Color) -> Color {
        color.opacity(colorScheme == .dark ? 1 : 0.35)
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
    DeviceDetailView(udid: nil, osName: "macOS", values: DeviceValues(.preview))
        .frame(width: 640, height: 400)
}
#endif
