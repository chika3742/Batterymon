import CLibimobiledevice
import Foundation
import os
import Synchronization

/// A device appearing in or leaving usbmuxd's list, over one connection (USB or Wi-Fi).
nonisolated struct IOSDeviceEvent: Sendable {
    enum Kind { case added, removed, paired }

    let udid: DeviceID
    let kind: Kind
    let network: Bool
}

/// Reads iPhones and iPads, each through its own IOSDevice, and reports usbmuxd's device events.
nonisolated final class IOSCollector: BatterySource {
    private let devices = Mutex<[DeviceID: IOSDevice]>([:])
    private let nameContinuation: AsyncStream<(DeviceID, String)>.Continuation
    /// Each successful read's device name, so that a renamed device shows its new name.
    let names: AsyncStream<(DeviceID, String)>

    init() {
        (names, nameContinuation) = AsyncStream.makeStream(of: (DeviceID, String).self)
    }

    func identify(_ id: DeviceID) async -> IOSIdentity {
        await device(id).identify()
    }

    @concurrent func fetch(_ id: DeviceID) async throws(FetchError) -> BatteryReading {
        let (reading, name) = try await device(id).read()
        nameContinuation.yield((id, name))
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
        let (stream, continuation) = AsyncStream.makeStream(of: IOSDeviceEvent.self)
        // Released never: the subscription lasts as long as the app.
        let box = Unmanaged.passRetained(EventBox(continuation)).toOpaque()
        var context: idevice_subscription_context_t?
        let result = idevice_events_subscribe(&context, { event, userData in
            guard let event, let userData, let udid = event.pointee.udid else { return }
            let kind: IOSDeviceEvent.Kind? = switch event.pointee.event {
            case IDEVICE_DEVICE_ADD: .added
            case IDEVICE_DEVICE_REMOVE: .removed
            case IDEVICE_DEVICE_PAIRED: .paired
            default: nil
            }
            guard let kind else { return }
            Unmanaged<EventBox>.fromOpaque(userData).takeUnretainedValue().continuation.yield(IOSDeviceEvent(
                udid: String(cString: udid), kind: kind, network: event.pointee.conn_type == CONNECTION_NETWORK))
        }, box)
        if result != IDEVICE_E_SUCCESS {
            Logger.iosCollector.error("idevice_events_subscribe failed: idevice \(result.rawValue, privacy: .public)")
        }
        return stream
    }

    private final class EventBox: Sendable {
        let continuation: AsyncStream<IOSDeviceEvent>.Continuation

        init(_ continuation: AsyncStream<IOSDeviceEvent>.Continuation) {
            self.continuation = continuation
        }
    }
}
