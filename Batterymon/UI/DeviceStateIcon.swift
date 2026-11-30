import SwiftUI

/// Next to a device's name: the yellow warning after a failed fetch, with the reason on hover, or the offline icon
/// for an iPhone or iPad unlisted since launch or for 10 min. Nothing otherwise.
struct DeviceStateIcon: View {
    @Environment(DeviceManager.self) private var devices
    let udid: DeviceID

    var body: some View {
        if let warning = devices.statuses[udid]?.warning {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.yellow)
                .help(warning.message)
        } else if udid != devices.macID, !devices.isOnline(udid) {
            // Ten seconds is close enough for the 10 min.
            TimelineView(.periodic(from: .now, by: 10)) { context in
                if devices.showsOffline(udid, at: context.date) {
                    Image(systemName: "wifi.slash")
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}
