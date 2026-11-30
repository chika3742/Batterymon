internal import CLibimobiledevice
import Foundation

/// One iPhone or iPad. Every libimobiledevice call runs on its own serial queue, so a slow device holds up neither
/// the main thread nor the shared threads of Swift Concurrency. Each call opens the device and closes it again.
public actor IOSDevice {
    /// What a connected device turned out to be.
    @frozen public enum Identity: Equatable, Sendable {
        /// Its lockdown DeviceClass (such as "iPhone") and DeviceName.
        case device(deviceClass: String, name: String)
        /// usbmuxd holds no pair record for it: it does not trust this Mac yet.
        case unpaired
        case failed(ConnectorError)
    }

    /// The battery's two IORegistry entries, as binary property list data, and the lockdown values read with them.
    public struct Reading: Sendable {
        public let battery: Data
        public let pack: Data
        public let name: String
        public let osVersion: String
        public let osBuild: String
    }

    public nonisolated let udid: String
    private let queue = DispatchSerialQueue(label: "net.chikach.batterymon.device")

    public init(udid: String) {
        self.udid = udid
    }

    public nonisolated var unownedExecutor: UnownedSerialExecutor {
        queue.asUnownedSerialExecutor()
    }

    /// Never opens lockdown without a pair record: the handshake would then start pairing, and the device would ask
    /// whether to trust this Mac.
    public func identify() -> Identity {
        guard pairRecordResult() == 0 else { return .unpaired }
        do throws(ConnectorError) {
            let device = try open()
            defer { idevice_free(device) }
            let values = try lockdownValues(device, ["DeviceClass", "DeviceName"])
            return .device(deviceClass: values[0], name: values[1])
        } catch {
            return .failed(error)
        }
    }

    public func read() throws(ConnectorError) -> Reading {
        let pairRecord = pairRecordResult()
        guard pairRecord == 0 else { throw .usbmuxd(pairRecord) }
        let device = try open()
        defer { idevice_free(device) }
        // Lockdown is closed again before diagnostics_relay starts a session of its own.
        let values = try lockdownValues(device, ["DeviceName", "ProductVersion", "BuildVersion"])

        var relay: diagnostics_relay_client_t?
        let started = diagnostics_relay_client_start_service(device, &relay, "Batterymon")
        guard started == DIAGNOSTICS_RELAY_E_SUCCESS, let relay else { throw .diagnosticsRelay(started.rawValue) }
        defer {
            diagnostics_relay_goodbye(relay)
            diagnostics_relay_client_free(relay)
        }
        return Reading(battery: try entry(relay, "AppleSmartBattery"), pack: try entry(relay, "AppleSmartBatteryPack"),
                       name: values[0], osVersion: values[1], osBuild: values[2])
    }

    private func pairRecordResult() -> Int32 {
        var data: UnsafeMutablePointer<CChar>?
        var size: UInt32 = 0
        let result = usbmuxd_read_pair_record(udid, &data, &size)
        free(data)
        return result
    }

    /// Over USB when the device is on both USB and Wi-Fi, the library's default.
    private func open() throws(ConnectorError) -> idevice_t {
        var device: idevice_t?
        let options = idevice_options(IDEVICE_LOOKUP_USBMUX.rawValue | IDEVICE_LOOKUP_NETWORK.rawValue)
        let result = idevice_new_with_options(&device, udid, options)
        guard result == IDEVICE_E_SUCCESS, let device else { throw .idevice(result.rawValue) }
        return device
    }

    /// The string values of the given lockdown keys, in order. A missing or non-string value fails with its key.
    private func lockdownValues(_ device: idevice_t, _ keys: [String]) throws(ConnectorError) -> [String] {
        var client: lockdownd_client_t?
        let handshake = lockdownd_client_new_with_handshake(device, &client, "Batterymon")
        guard handshake == LOCKDOWN_E_SUCCESS, let client else { throw .lockdown(handshake.rawValue) }
        defer { lockdownd_client_free(client) }
        var values: [String] = []
        for key in keys {
            var node: plist_t?
            let result = lockdownd_get_value(client, nil, key, &node)
            guard result == LOCKDOWN_E_SUCCESS, let node else { throw .lockdown(result.rawValue) }
            defer { plist_free(node) }
            var text: UnsafeMutablePointer<CChar>?
            plist_get_string_val(node, &text)
            guard let text else { throw .missing(key) }
            defer { plist_mem_free(text) }
            values.append(String(cString: text))
        }
        return values
    }

    /// The entry's properties as binary property list data, as the Mac collector hands them over.
    private func entry(_ relay: diagnostics_relay_client_t, _ name: String) throws(ConnectorError) -> Data {
        var result: plist_t?
        let queried = diagnostics_relay_query_ioregistry_entry(relay, name, "", &result)
        guard queried == DIAGNOSTICS_RELAY_E_SUCCESS, let result else { throw .diagnosticsRelay(queried.rawValue) }
        defer { plist_free(result) }
        guard let properties = plist_dict_get_item(result, "IORegistry") else { throw .missing(name) }
        var bytes: UnsafeMutablePointer<CChar>?
        var length: UInt32 = 0
        guard plist_to_bin(properties, &bytes, &length) == PLIST_ERR_SUCCESS, let bytes else { throw .missing("plist") }
        defer { plist_mem_free(bytes) }
        return Data(bytes: bytes, count: Int(length))
    }
}
