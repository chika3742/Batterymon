import SwiftData
import SwiftUI

@main struct BatterymonApp: App {
    /// Xcode runs the whole app to host tests and previews; it must then leave the user's history and devices alone.
    static let isHostingTestsOrPreviews = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
        || ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1"

    @NSApplicationDelegateAdaptor private var appDelegate: AppDelegate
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
        // Tall enough for the current values and the chart without scrolling.
        .defaultSize(width: 900, height: 760)
        // The app starts without a window or Dock icon.
        .defaultLaunchBehavior(.suppressed)
        .restorationBehavior(.disabled)
        .modelContainer(container)
        // The app menu exists while the main window is open; its About panel lists the software in the app.
        .commands {
            CommandGroup(replacing: .appInfo) {
                Button("Batterymonについて") {
                    NSApp.orderFrontStandardAboutPanel(options: [.credits: Credits.text])
                }
            }
        }

        Settings {
            SettingsView()
                .environment(devices)
        }
        .modelContainer(container)
    }
}

/// Keeps the app running with no window open. SwiftUI quits an app whose only window scene is a Window when its
/// last window closes, and the menu bar item's window counts as one.
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }
}
