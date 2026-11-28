import os
import ServiceManagement
import SwiftUI

/// The max capacity definition and launch at login. Launch at login is not stored: the login item's status is
/// the only source.
struct SettingsView: View {
    @AppStorage(.maxCapacityDefinition) private var definition: MaxCapacityDefinition
    @State private var launchesAtLogin = SMAppService.mainApp.status == .enabled

    var body: some View {
        Form {
            Picker("最大容量の定義", selection: $definition) {
                Text("公称値 (Appleの表示)").tag(MaxCapacityDefinition.nominal)
                Text("生の値").tag(MaxCapacityDefinition.raw)
            }
            .pickerStyle(.radioGroup)
            Toggle("ログイン時に起動", isOn: Binding(get: { launchesAtLogin }, set: setLaunchAtLogin))
        }
        .padding(20)
        .fixedSize()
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

#Preview {
    SettingsView()
}
