import AppKit

/// Owns the schedulers and feeds them the app's state: whether Batterymon is the frontmost app, whether the main
/// window is open and not minimized, and wake from sleep. The external group joins in step 7, with its collector.
@MainActor final class RefreshController {
    static let shared = RefreshController()

    private var mac: RefreshScheduler<SuspendingClock>?
    private var observations: [NotificationCenter.ObservationToken] = []

    func start(devices: DeviceManager) {
        guard let id = MacCollector.hardwareUUID() else { return }
        devices.addMac(id)
        let mac = RefreshScheduler(group: .mac(id), clock: SuspendingClock(), now: { .now }, source: MacCollector())
        mac.onResult = devices.handle
        self.mac = mac
        let center = NotificationCenter.default
        observations = [
            center.addObserver(of: NSApplication.self, for: .didBecomeActive) { _ in mac.appActiveChanged(true) },
            center.addObserver(of: NSApplication.self, for: .didResignActive) { _ in mac.appActiveChanged(false) },
            // Opening and closing come from the main window's view; minimizing does not reach it.
            center.addObserver(of: NSWindow.self, for: .didMiniaturize) { [weak self] message in
                if message.window.identifier?.rawValue == MainWindowView.id { self?.mainWindowChanged(visible: false) }
            },
            center.addObserver(of: NSWindow.self, for: .didDeminiaturize) { [weak self] message in
                if message.window.identifier?.rawValue == MainWindowView.id { self?.mainWindowChanged(visible: true) }
            },
            NSWorkspace.shared.notificationCenter.addObserver(of: NSWorkspace.self, for: .didWake) { _ in mac.didWake() },
        ]
        mac.start()
    }

    func mainWindowChanged(visible: Bool) {
        mac?.mainWindowChanged(visible: visible)
    }
}
