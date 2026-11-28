import SwiftUI

@main struct BatterymonApp: App {
    var body: some Scene {
        MenuBarExtra {
            PopoverView()
        } label: {
            // Placeholder until step 6 shows the Mac's system power.
            Text(verbatim: "– W")
        }
        .menuBarExtraStyle(.window)

        Window("Batterymon", id: MainWindowView.id) {
            MainWindowView()
        }
        // The app starts without a window or Dock icon.
        .defaultLaunchBehavior(.suppressed)
        .restorationBehavior(.disabled)

        Settings {
            SettingsView()
        }
    }
}
