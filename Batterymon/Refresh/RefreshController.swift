import AppKit
import MobileDeviceConnector

/// Owns the schedulers and feeds them the app's state: whether Batterymon is the frontmost app, whether the main
/// window is open and not minimized, and wake from sleep. It also turns usbmuxd's events into the online list and
/// decides which iPhones and iPads are fetched: those that trust this Mac and are not blacklisted.
@MainActor final class RefreshController {
    static let shared = RefreshController()

    private let collector = IOSCollector()
    private var devices: DeviceManager?
    private var external: RefreshScheduler<SuspendingClock>?
    private var schedulers: [RefreshScheduler<SuspendingClock>] = []
    /// Per device, the connections usbmuxd lists: true for Wi-Fi, false for USB. A device on both is one device.
    private var connections: [DeviceID: Set<Bool>] = [:]
    /// Listed but not identified yet: it does not trust this Mac, or lockdown failed. Retried at each periodic fetch
    /// of the external group and at usbmuxd's paired event.
    private var waiting: Set<DeviceID> = []
    private var identifying: Set<DeviceID> = []
    private var observations: [NotificationCenter.ObservationToken] = []
    private var tasks: [Task<Void, Never>] = []

    func start(devices: DeviceManager) {
        self.devices = devices
        let external = RefreshScheduler(group: .external, clock: SuspendingClock(), now: { .now }, source: collector)
        external.onResult = devices.handle
        external.onPeriodicFetch = { [weak self] in self?.waiting.forEach { self?.identify($0) } }
        self.external = external
        schedulers = [external]
        if let id = MacCollector.hardwareUUID() {
            devices.addMac(id)
            let mac = RefreshScheduler(group: .mac(id), clock: SuspendingClock(), now: { .now }, source: MacCollector())
            mac.onResult = devices.handle
            schedulers.append(mac)
        }
        devices.onBlacklistChange = { [weak self] id, blacklisted in
            if blacklisted { self?.external?.deviceDisconnected(id) } else { self?.connect(id) }
        }

        let center = NotificationCenter.default
        observations = [
            center.addObserver(of: NSApplication.self, for: .didBecomeActive) { [weak self] _ in
                self?.schedulers.forEach { $0.appActiveChanged(true) }
            },
            center.addObserver(of: NSApplication.self, for: .didResignActive) { [weak self] _ in
                self?.schedulers.forEach { $0.appActiveChanged(false) }
            },
            // Opening and closing come from the main window's view; minimizing does not reach it.
            center.addObserver(of: NSWindow.self, for: .didMiniaturize) { [weak self] message in
                if message.window.identifier?.rawValue == MainWindowView.id { self?.mainWindowChanged(visible: false) }
            },
            center.addObserver(of: NSWindow.self, for: .didDeminiaturize) { [weak self] message in
                if message.window.identifier?.rawValue == MainWindowView.id { self?.mainWindowChanged(visible: true) }
            },
            NSWorkspace.shared.notificationCenter.addObserver(of: NSWorkspace.self, for: .didWake) { [weak self] _ in
                self?.schedulers.forEach { $0.didWake() }
            },
        ]
        let collector = collector
        tasks = [
            Task { [weak self] in
                for await event in IOSCollector.events() { self?.handle(event) }
            },
            Task {
                for await (id, name) in collector.names { devices.rename(id, name) }
            },
        ]
        schedulers.forEach { $0.start() }
    }

    func mainWindowChanged(visible: Bool) {
        schedulers.forEach { $0.mainWindowChanged(visible: visible) }
    }

    /// The popover's reload button: every online iPhone and iPad.
    func reload() {
        external?.reload()
    }

    private func handle(_ event: IOSDeviceEvent) {
        let id = event.udid
        switch event.kind {
        case .added:
            let wasListed = connections[id] != nil
            connections[id, default: []].insert(event.network)
            guard !wasListed else { return }
            devices?.setListed(id, true)
            connect(id)
        case .removed:
            connections[id]?.remove(event.network)
            guard connections[id]?.isEmpty == true else { return }
            connections[id] = nil
            waiting.remove(id)
            devices?.setListed(id, false)
            external?.deviceDisconnected(id)
        case .paired:
            if waiting.contains(id) { identify(id) }
        }
    }

    /// A known device goes straight to the scheduler, whose reads also refresh its name. A blacklisted one is only
    /// identified, for its name in Settings.
    private func connect(_ id: DeviceID) {
        guard let devices, devices.isOnline(id) else { return }
        if devices.rows[id] != nil, !devices.blacklist.contains(id) {
            external?.deviceConnected(id)
        } else {
            identify(id)
        }
    }

    private func identify(_ id: DeviceID) {
        guard !identifying.contains(id) else { return }
        identifying.insert(id)
        Task {
            let identity = await collector.identify(id)
            identifying.remove(id)
            guard let devices, devices.isOnline(id) else { return }
            waiting.remove(id)
            switch identity {
            case .device(let kind, let name):
                if devices.blacklist.contains(id) { return devices.setLiveName(id, name) }
                devices.addDevice(id, kind: kind, name: name)
                external?.deviceConnected(id)
            case .other:
                break
            case .unpaired, .failed:
                waiting.insert(id)
            }
        }
    }
}
