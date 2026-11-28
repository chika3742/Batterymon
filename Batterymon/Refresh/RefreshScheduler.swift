import Foundation

/// A success this recent skips a fetch: 1 min, less 1 s of slack. Periodic fetches 1 min apart are timed on the
/// clock but compared with `now`, so the gap between them can measure a hair under 60 s.
private let recentSuccess: TimeInterval = 59

/// Decides when each device is fetched. There is one per group: the Mac, and the external devices (iPhone / iPad).
/// Waiting uses `clock` (SuspendingClock in the app, which stops while the Mac sleeps). Elapsed-time checks use `now`
/// (Date.init in the app), which keeps counting through sleep, so the fetch on wake is not skipped.
final class RefreshScheduler<C: Clock<Duration>> {
    enum Group {
        case mac(DeviceID)
        case external
    }

    var onResult: (DeviceID, Result<BatteryReading, FetchError>) -> Void = { _, _ in }
    /// At each periodic fetch, reload included.
    var onPeriodicFetch: () -> Void = {}

    /// When the timer fires next: the start of the previous periodic fetch plus the current interval.
    private(set) var nextPeriodicFetch: C.Instant?
    private(set) var fetching: Set<DeviceID> = []

    private let group: Group
    private let clock: C
    private let now: () -> Date
    private let source: any BatterySource
    private var appActive = false
    private var mainWindowVisible = false
    private var online: Set<DeviceID> = []
    private var lastSuccess: [DeviceID: Date] = [:]
    private var periodicStart: C.Instant?
    private var timer: Task<Void, Never>?

    init(group: Group, clock: C, now: @escaping () -> Date, source: any BatterySource) {
        self.group = group
        self.clock = clock
        self.now = now
        self.source = source
        if case .mac(let id) = group { online = [id] }
    }

    isolated deinit {
        timer?.cancel()
    }

    /// The first periodic fetch; the timer counts from here.
    func start() {
        periodicFetch()
    }

    func appActiveChanged(_ active: Bool) {
        appActive = active
        restartTimer()
    }

    /// `visible` means open and not minimized. Becoming visible fetches at once.
    func mainWindowChanged(visible: Bool) {
        let shown = visible && !mainWindowVisible
        mainWindowVisible = visible
        if shown { fetch(online, skippingRecent: true) }
        restartTimer()
    }

    func didWake() {
        fetch(online, skippingRecent: true)
    }

    func reload() {
        guard isExternal else { return }
        periodicFetch()
    }

    func deviceConnected(_ id: DeviceID) {
        guard isExternal else { return }
        online.insert(id)
        fetch([id], skippingRecent: true)
    }

    func deviceDisconnected(_ id: DeviceID) {
        guard isExternal else { return }
        online.remove(id)
    }

    private var isExternal: Bool {
        if case .external = group { true } else { false }
    }

    private var interval: Duration {
        switch group {
        case .mac: .seconds(30)
        case .external where !mainWindowVisible: .seconds(3600)
        case .external: appActive ? .seconds(60) : .seconds(600)
        }
    }

    private func periodicFetch() {
        periodicStart = clock.now
        onPeriodicFetch()
        // The Mac's timer has no skip rule; every fetch of the external group has one.
        fetch(online, skippingRecent: isExternal)
        restartTimer()
    }

    /// A deadline already passed, as after an interval change, fires at once.
    private func restartTimer() {
        guard let periodicStart else { return }
        timer?.cancel()
        let deadline = periodicStart.advanced(by: interval)
        nextPeriodicFetch = deadline
        timer = Task { [weak self, clock] in
            // With the default tolerance the wait ends 1–2 s late, and each late start pushes back the next one.
            do { try await clock.sleep(until: deadline, tolerance: .zero) } catch { return }
            // Cancelled after waking but before running here.
            guard !Task.isCancelled else { return }
            self?.periodicFetch()
        }
    }

    /// A device that is already being fetched is not requested again.
    private func fetch(_ ids: Set<DeviceID>, skippingRecent: Bool) {
        let started = now()
        for id in ids where !fetching.contains(id) {
            if skippingRecent, let last = lastSuccess[id], started.timeIntervalSince(last) < recentSuccess { continue }
            fetching.insert(id)
            // A task of its own, so that restarting the timer does not cancel it.
            Task {
                let result: Result<BatteryReading, FetchError>
                do throws(FetchError) { result = .success(try await source.fetch(id)) } catch { result = .failure(error) }
                fetching.remove(id)
                // The start, not the end, so that fetches 1 min apart are not skipped. Failures do not count.
                if case .success = result { lastSuccess[id] = started }
                onResult(id, result)
            }
        }
    }
}
