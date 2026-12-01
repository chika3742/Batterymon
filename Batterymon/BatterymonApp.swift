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
        // Registering the login agent starts it at once, beside the copy that registered it.
        if AppDelegate.launchedAtLogin && NSRunningApplication.runningApplications(
            withBundleIdentifier: Bundle.main.bundleIdentifier ?? ""
        ).contains(where: { $0.processIdentifier != ProcessInfo.processInfo.processIdentifier }) { exit(0) }
        
        if AppDelegate.launchedAtLogin {
            Self.detachAppFromAgent()
        }
        
        UserDefaults.standard.registerInitialValues()
        UserDefaults.standard.saveDayTimeZoneIfNeeded()
        devices = DeviceManager(context: container.mainContext, dayTimeZone: UserDefaults.standard.dayTimeZone)
        if !Self.isHostingTestsOrPreviews { RefreshController.shared.start(devices: devices) }
    }
    
    private static func detachAppFromAgent() {
        let config = NSWorkspace.OpenConfiguration()
        config.arguments = [AppDelegate.silentArgument]
        config.activates = false
        config.createsNewApplicationInstance = true
        let failed = DispatchSemaphore(value: 0)
        NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: config) { app, error in
            if error == nil {
                exit(0)
            }
            failed.signal()
        }
        _ = failed.wait(timeout: .now() + 10)
    }

    var body: some Scene {
        // Given to each view: with .environment on the scene, the app stopped for want of a DeviceManager.
        // Left out of the menu bar while Xcode hosts tests or previews, where it would only show – W.
        MenuBarExtra(isInserted: .constant(!Self.isHostingTestsOrPreviews)) {
            PopoverView()
                .environment(devices)
        } label: {
            MenuBarLabel(app: appDelegate)
                .environment(devices)
        }
        .menuBarExtraStyle(.window)
        .modelContainer(container)

        Window("Batterymon", id: MainWindowView.id) {
            MainWindowView()
                .environment(devices)
        }
        // Tall enough for the current values and the chart without scrolling.
        .defaultSize(width: 900, height: 680)
        // Opened by the app delegate instead, which knows whether the app was launched at login.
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

/// Asks for the main window when the app is opened other than at login, and keeps the app running with no window
/// open.
@Observable final class AppDelegate: NSObject, NSApplicationDelegate {
    /// Passed by the login agent, which runs the app's executable itself rather than through Launch Services.
    static let loginArgument = "--launched-at-login"
    static let silentArgument = "--silent"
    static let launchedAtLogin = ProcessInfo.processInfo.arguments.contains(loginArgument)
    static let silent = ProcessInfo.processInfo.arguments.contains(silentArgument)

    /// Set when the main window should open; the menu bar label opens it and clears this.
    var opensMainWindow = false

    /// Out of the Dock until the main window opens. Set before the app finishes launching, so that it never shows
    /// there.
    func applicationWillFinishLaunching(_ notification: Notification) {
        if Self.silent || BatterymonApp.isHostingTestsOrPreviews { NSApp.setActivationPolicy(.accessory) }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        opensMainWindow = !Self.silent && !BatterymonApp.isHostingTestsOrPreviews
    }

    /// The app opened again while it runs, from the Finder, Spotlight or the Dock. True keeps AppKit restoring a
    /// minimized window.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        opensMainWindow = true
        return true
    }

    /// SwiftUI quits an app whose only window scene is a Window when its last window closes, and the menu bar item's
    /// window counts as one.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }
}
