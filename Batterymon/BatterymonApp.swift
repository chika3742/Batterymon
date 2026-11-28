import SwiftData
import SwiftUI

@main struct BatterymonApp: App {
    /// Xcode runs the whole app to host tests and previews; it must then leave the user's history and devices alone.
    static let isHostingTestsOrPreviews = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
        || ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1"

    private let container = Store.makeContainer(inMemory: isHostingTestsOrPreviews)
    private let devices: DeviceManager

    init() {
        UserDefaults.standard.registerInitialValues()
        UserDefaults.standard.saveDayTimeZoneIfNeeded()
        devices = DeviceManager(context: container.mainContext, dayTimeZone: UserDefaults.standard.dayTimeZone)
        if !Self.isHostingTestsOrPreviews { RefreshController.shared.start(devices: devices) }
    }

    var body: some Scene {
        MenuBarExtra {
            PopoverView()
        } label: {
            // Placeholder until step 6 shows the Mac's system power.
            Text(verbatim: "– W")
        }
        .menuBarExtraStyle(.window)
        .modelContainer(container)

        Window("Batterymon", id: MainWindowView.id) {
            MainWindowView()
        }
        // The app starts without a window or Dock icon.
        .defaultLaunchBehavior(.suppressed)
        .restorationBehavior(.disabled)
        .modelContainer(container)

        Settings {
            SettingsView()
        }
        .modelContainer(container)
    }
}
