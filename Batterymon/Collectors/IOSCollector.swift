import Foundation
import MobileDeviceConnector
import os
import Synchronization

/// What a connected device turned out to be.
nonisolated enum IOSIdentity: Equatable, Sendable {
    case device(kind: DeviceKind, name: String)
    /// Not an iPhone or iPad: ignored.
    case other
    /// usbmuxd holds no pair record for it: it does not trust this Mac yet.
    case unpaired
    case failed(FetchError)

    init(_ identity: IOSDevice.Identity) {
        self = switch identity {
        case .device(let deviceClass, let name):
            DeviceKind(deviceClass: deviceClass).map { .device(kind: $0, name: name) } ?? .other
        case .unpaired: .unpaired
        case .failed(let error): .failed(FetchError(error))
        }
    }
}

/// Reads iPhones and iPads through MobileDeviceConnector, each through its own IOSDevice, and reports usbmuxd's
/// device events.
nonisolated final class IOSCollector: BatterySource {
    private let devices = Mutex<[DeviceID: IOSDevice]>([:])
    private let nameContinuation: AsyncStream<(DeviceID, String)>.Continuation
    /// Each successful read's device name, so that a renamed device shows its new name.
    let names: AsyncStream<(DeviceID, String)>

    init() {
        (names, nameContinuation) = AsyncStream.makeStream(of: (DeviceID, String).self)
    }

    func identify(_ id: DeviceID) async -> IOSIdentity {
        IOSIdentity(await device(id).identify())
    }

    @concurrent func fetch(_ id: DeviceID) async throws(FetchError) -> BatteryReading {
        let timestamp = Date.now
        let read: IOSDevice.Reading
        do {
            read = try await device(id).read()
        } catch {
            throw FetchError(error)
        }
        let reading: BatteryReading
        do {
            reading = try BatteryReading(battery: read.battery, pack: read.pack, osVersion: read.osVersion,
                                         osBuild: read.osBuild, timestamp: timestamp)
        } catch {
            throw .decoding(error)
        }
        nameContinuation.yield((id, read.name))
        return reading
    }

    private func device(_ id: DeviceID) -> IOSDevice {
        devices.withLock { devices in
            if let device = devices[id] { return device }
            let device = IOSDevice(udid: id)
            devices[id] = device
            return device
        }
    }

    /// usbmuxd's events, from now on for the life of the app. A failure to subscribe is logged and gives no events.
    static func events() -> AsyncStream<IOSDeviceEvent> {
        do {
            return try IOSDeviceEvent.subscribe()
        } catch {
            Logger.iosCollector.error("idevice_events_subscribe failed: \(FetchError(error).code, privacy: .public)")
            return AsyncStream { $0.finish() }
        }
    }
}
