import SwiftUI

/// The Mac's system power, or a dash before the first fetch and while fetches fail.
struct MenuBarLabel: View {
    @Environment(DeviceManager.self) private var devices

    var body: some View {
        if let reading = devices.currentMacReading {
            Text("\((Decimal(reading.systemPower) / 1000).oneDecimal) W")
        } else {
            Text(verbatim: "– W")
        }
    }
}
