import SwiftUI

/// Next to a device's name: the yellow warning after a failed fetch, with the reason on hover, or the offline icon
/// for an iPhone or iPad that is not listed. Nothing otherwise.
struct DeviceStateIcon: View {
    @Environment(DeviceManager.self) private var devices
    let udid: DeviceID

    var body: some View {
        if let warning = devices.statuses[udid]?.warning {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.yellow)
                .help(warning.message)
        } else if udid != devices.macID, !devices.isOnline(udid) {
            Image(systemName: "wifi.slash")
                .foregroundStyle(.secondary)
        }
    }
}
