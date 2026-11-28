import SwiftUI

/// A sidebar of devices and the selected one's detail. The selection is kept in UserDefaults; a device that is not
/// listed any more falls back to the Mac.
struct MainWindowView: View {
    static let id = "main"

    @Environment(DeviceManager.self) private var devices
    @AppStorage(DefaultsKey.selectedDeviceUDID.rawValue) private var selection: String?

    var body: some View {
        let macStatus = devices.macID.flatMap { devices.statuses[$0] }
        // Read each time it is shown, so that a rename in System Settings shows up.
        let macName = MacCollector().computerName() ?? "Mac"
        NavigationSplitView {
            List(selection: $selection) {
                if let macID = devices.macID {
                    DeviceRow(icon: "laptopcomputer", name: macName, status: macStatus)
                        .tag(macID)
                }
            }
        } detail: {
            DeviceDetailView(osName: "macOS", reading: macStatus?.reading)
                .navigationTitle(macName)
        }
        .onAppear {
            if selection != devices.macID { selection = devices.macID }
        }
        // LSUIElement starts the app without a Dock icon; it is shown only while this window exists.
        .onAppear {
            NSApp.setActivationPolicy(.regular)
            RefreshController.shared.mainWindowChanged(visible: true)
        }
        .onDisappear {
            NSApp.setActivationPolicy(.accessory)
            RefreshController.shared.mainWindowChanged(visible: false)
        }
    }
}

/// A sidebar row: the device type, its name with the warning after a failed fetch, and its battery level.
private struct DeviceRow: View {
    let icon: String
    let name: String
    let status: DeviceManager.Status?

    var body: some View {
        HStack {
            Image(systemName: icon)
            Text(verbatim: name)
            if let warning = status?.warning {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.yellow)
                    .help(warning.message)
            }
            Spacer()
            (status?.reading.map { Text("\($0.level)%") } ?? Text(verbatim: "–"))
                .monospacedDigit()
                .foregroundStyle(.secondary)
        }
    }
}

#if DEBUG
#Preview {
    MainWindowView()
        .environment(DeviceManager.preview(.success(.preview)))
        .frame(width: 900, height: 700)
}
#endif
