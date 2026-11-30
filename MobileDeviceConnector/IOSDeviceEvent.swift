internal import CLibimobiledevice

/// A device appearing in or leaving usbmuxd's list, over one connection (USB or Wi-Fi).
public struct IOSDeviceEvent: Sendable {
    @frozen public enum Kind: Sendable { case added, removed, paired }

    public let udid: String
    public let kind: Kind
    public let network: Bool

    /// usbmuxd's events, from now on for the life of the app.
    public static func subscribe() throws(ConnectorError) -> AsyncStream<IOSDeviceEvent> {
        let (stream, continuation) = AsyncStream.makeStream(of: IOSDeviceEvent.self)
        // Released only on failure: the subscription lasts as long as the app.
        let box = Unmanaged.passRetained(EventBox(continuation))
        var context: idevice_subscription_context_t?
        let result = idevice_events_subscribe(&context, { event, userData in
            guard let event, let userData, let udid = event.pointee.udid else { return }
            let kind: Kind? = switch event.pointee.event {
            case IDEVICE_DEVICE_ADD: .added
            case IDEVICE_DEVICE_REMOVE: .removed
            case IDEVICE_DEVICE_PAIRED: .paired
            default: nil
            }
            guard let kind else { return }
            Unmanaged<EventBox>.fromOpaque(userData).takeUnretainedValue().continuation.yield(IOSDeviceEvent(
                udid: String(cString: udid), kind: kind, network: event.pointee.conn_type == CONNECTION_NETWORK))
        }, box.toOpaque())
        guard result == IDEVICE_E_SUCCESS else {
            box.release()
            throw .idevice(result.rawValue)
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
