import SwiftData
import SwiftUI

/// A sidebar of devices and the selected one's detail. The selection is kept in UserDefaults; a device that is not
/// listed any more falls back to the Mac.
struct MainWindowView: View {
    static let id = "main"

    @Environment(DeviceManager.self) private var devices
    @AppStorage(DefaultsKey.selectedDeviceUDID.rawValue) private var selection: String?
    @State private var deleting: Device?

    var body: some View {
        // Read each time it is shown, so that a rename in System Settings shows up.
        let macName = MacCollector().computerName() ?? "Mac"
        NavigationSplitView {
            List(selection: $selection) {
                if let macID = devices.macID {
                    DeviceRow(icon: "laptopcomputer", name: macName, udid: macID)
                        .tag(macID)
                }
                if devices.externalDevices.count >= 1 {
                    Divider()
                }
                ForEach(devices.externalDevices) { device in
                    // Works around a macOS Xcode Previews crash with a custom row
                    // directly in a List's ForEach: https://developer.apple.com/forums/thread/803429
                    ZStack {
                        DeviceRow(icon: device.kind == .iPad ? "ipad" : "iphone", name: device.name ?? "", udid: device.udid)
                    }.tag(device.udid)
                        .contextMenu {
                            Button("削除…") { deleting = device }
                        }
                }
                .onMove(perform: devices.moveDevices)
            }
            // Wide enough for a name such as "iPhone (2)" with its icons and level.
            .navigationSplitViewColumnWidth(min: 150, ideal: 220)
        } detail: {
            if let selection, let device = devices.rows[selection], device.kind != .mac {
                DeviceDetailView(udid: selection, osName: device.kind == .iPad ? "iPadOS" : "iOS", values: devices.values(selection))
                    .navigationTitle(device.name ?? "")
            } else {
                DeviceDetailView(udid: devices.macID, osName: "macOS", values: devices.macID.flatMap(devices.values))
                    .navigationTitle(macName)
            }
        }
        .alert(
            "「\(deleting?.name ?? "")」を削除しますか？", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
            presenting: deleting
        ) { device in
            Button("削除", role: .destructive) { devices.delete(device.udid) }
            Button("キャンセル", role: .cancel) {}
        } message: { _ in
            Text("このデバイスの履歴も削除されます。設定から再追加するまで、表示も取得もしません。")
        }
        .onAppear(perform: selectTheMacIfGone)
        .onChange(of: devices.rows.count, selectTheMacIfGone)
        // The Dock icon is shown only while this window exists.
        .onAppear {
            NSApp.setActivationPolicy(.regular)
            RefreshController.shared.mainWindowChanged(visible: true)
        }
        .onDisappear {
            NSApp.setActivationPolicy(.accessory)
            RefreshController.shared.mainWindowChanged(visible: false)
        }
    }

    private func selectTheMacIfGone() {
        if selection.map({ devices.rows[$0] == nil }) ?? true { selection = devices.macID }
    }

    /// Opens the window in front and key. An accessory app is not activated by opening a window, and the popover keeps
    /// the key focus, so the window would stay inactive. The window exists once this turn of the run loop is over.
    static func open(with openWindow: OpenWindowAction) {
        openWindow(id: id)
        NSApp.activate()
        DispatchQueue.main.async {
            NSApp.windows.first { $0.identifier?.rawValue == id }?.makeKeyAndOrderFront(nil)
        }
    }
}

/// A sidebar row: the device type, its name with the warning or offline icon, and its battery level.
private struct DeviceRow: View {
    @Environment(DeviceManager.self) private var devices
    let icon: String
    let name: String
    let udid: DeviceID

    var body: some View {
        HStack {
            Image(systemName: icon)
            Text(verbatim: name)
            DeviceStateIcon(udid: udid)
            Spacer()
            (devices.values(udid)?.level.map { Text("\($0)%") } ?? Text(verbatim: "–"))
                .monospacedDigit()
                .foregroundStyle(.secondary)
        }
    }
}

#if DEBUG
#Preview {
    MainWindowView()
        .environment(DeviceManager.preview(.success(.preview), withExternalDevices: true))
        .modelContainer(Store.makeContainer(inMemory: true))
        .frame(width: 900, height: 680)
}
#endif
