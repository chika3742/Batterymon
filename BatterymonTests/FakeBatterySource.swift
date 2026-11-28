import Foundation
import Synchronization
@testable import Batterymon

/// Returns a scripted result per device, records each call, and can hold a fetch open until the test releases it.
nonisolated final class FakeBatterySource: BatterySource {
    private struct State {
        var failing: Set<DeviceID> = []
        var held: Set<DeviceID> = []
        var calls: [DeviceID] = []
        var waiting: [DeviceID: CheckedContinuation<Void, Never>] = [:]
    }

    private let state = Mutex(State())

    var calls: [DeviceID] { state.withLock { $0.calls } }

    func fail(_ id: DeviceID) {
        state.withLock { _ = $0.failing.insert(id) }
    }

    func hold(_ id: DeviceID) {
        state.withLock { _ = $0.held.insert(id) }
    }

    func release(_ id: DeviceID) {
        state.withLock { state in
            state.held.remove(id)
            return state.waiting.removeValue(forKey: id)
        }?.resume()
    }

    @concurrent func fetch(_ id: DeviceID) async throws(FetchError) -> BatteryReading {
        dispatchPrecondition(condition: .notOnQueue(.main))
        await withCheckedContinuation { continuation in
            let held = state.withLock { state in
                state.calls.append(id)
                if state.held.contains(id) { state.waiting[id] = continuation }
                return state.held.contains(id)
            }
            if !held { continuation.resume() }
        }
        if state.withLock({ $0.failing.contains(id) }) { throw FetchError(reason: .failed, code: "fake") }
        return .dummy()
    }
}

extension BatteryReading {
    /// A reading with made-up values and a dummy serial.
    nonisolated static func dummy(at timestamp: Date = .distantPast, temperature: Int = 3012, cycleCount: Int = 455) -> Self {
        BatteryReading(
            timestamp: timestamp, level: 80, designCapacity: 5100, nominalMaxCapacity: 4534, rawMaxCapacity: 4367,
            cycleCount: cycleCount, temperature: temperature, systemPower: 208, batteryPower: -208,
            batterySerial: "DUMMY-SERIAL", osVersion: "27.2", osBuild: "26B131")
    }
}
