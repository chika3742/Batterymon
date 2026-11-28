import os
import ServiceManagement
import SwiftUI

/// The max capacity definition, launch at login, and re-adding deleted devices that are connected. Launch at login
/// is not stored: the login item's status is the only source.
struct SettingsView: View {
    @Environment(DeviceManager.self) private var devices
    @AppStorage(.maxCapacityDefinition) private var definition: MaxCapacityDefinition
    @State private var launchesAtLogin = SMAppService.mainApp.status == .enabled

    var body: some View {
        // Grouped like System Settings.
        Form {
            Section {
                Picker("最大容量の定義", selection: $definition) {
                    Text("公称値 (Appleの表示)").tag(MaxCapacityDefinition.nominal)
                    Text("生の値").tag(MaxCapacityDefinition.raw)
                }
                .pickerStyle(.radioGroup)
                Toggle("ログイン時に起動", isOn: Binding(get: { launchesAtLogin }, set: setLaunchAtLogin))
            }
            Section("削除したデバイス") {
                if devices.connectedBlacklist.isEmpty { Text("なし") }
                ForEach(devices.connectedBlacklist, id: \.self) { id in
                    HStack {
                        // Without a name when lockdown has not answered yet.
                        Text(verbatim: devices.liveNames[id] ?? "–")
                        Spacer()
                        Button("再追加") { devices.removeFromBlacklist(id) }
                    }
                }
            }
        }
        .formStyle(.grouped)
        .scrollDisabled(true)
        .frame(width: 440)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func setLaunchAtLogin(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            let error = error as NSError
            Logger.settings.error("SMAppService.\(on ? "register" : "unregister", privacy: .public) failed: \(error.domain, privacy: .public) \(error.code, privacy: .public)")
        }
        launchesAtLogin = SMAppService.mainApp.status == .enabled
    }
}

#if DEBUG
#Preview {
    SettingsView()
        .environment(DeviceManager.preview(.success(.preview), withExternalDevices: true))
}
#endif
