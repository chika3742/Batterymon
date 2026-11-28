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
        // Given to each view: with .environment on the scene, the app stopped for want of a DeviceManager.
        // Left out of the menu bar while Xcode hosts tests or previews, where it would only show – W.
        MenuBarExtra(isInserted: .constant(!Self.isHostingTestsOrPreviews)) {
            PopoverView()
                .environment(devices)
        } label: {
            MenuBarLabel()
                .environment(devices)
        }
        .menuBarExtraStyle(.window)
        .modelContainer(container)

        Window("Batterymon", id: MainWindowView.id) {
            MainWindowView()
                .environment(devices)
        }
        // shortcut: a size to try until the charts are in (step 8), when it is decided.
        .defaultSize(width: 900, height: 700)
        // The app starts without a window or Dock icon.
        .defaultLaunchBehavior(.suppressed)
        .restorationBehavior(.disabled)
        .modelContainer(container)

        Settings {
            SettingsView()
                .environment(devices)
        }
        .modelContainer(container)
    }
}
