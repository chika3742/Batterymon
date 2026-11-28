import CLibimobiledevice
import Foundation

/// What a connected device turned out to be.
nonisolated enum IOSIdentity: Equatable, Sendable {
    case device(kind: DeviceKind, name: String)
    /// Not an iPhone or iPad: ignored.
    case other
    /// usbmuxd holds no pair record for it: it does not trust this Mac yet.
    case unpaired
    case failed(FetchError)
}

/// One iPhone or iPad. Every libimobiledevice call runs on its own serial queue, so a slow device holds up neither
/// the main thread nor the shared threads of Swift Concurrency. Each call opens the device and closes it again.
actor IOSDevice {
    nonisolated let udid: DeviceID
    private let queue = DispatchSerialQueue(label: "net.chikach.batterymon.device")

    init(udid: DeviceID) {
        self.udid = udid
    }

    nonisolated var unownedExecutor: UnownedSerialExecutor {
        queue.asUnownedSerialExecutor()
    }

    /// Never opens lockdown without a pair record: the handshake would then start pairing, and the device would ask
    /// whether to trust this Mac.
    func identify() -> IOSIdentity {
        guard pairRecordResult() == 0 else { return .unpaired }
        do throws(FetchError) {
            let device = try open()
            defer { idevice_free(device) }
            let values = try lockdownValues(device, ["DeviceClass", "DeviceName"])
            guard let kind = DeviceKind(deviceClass: values[0]) else { return .other }
            return .device(kind: kind, name: values[1])
        } catch {
            return .failed(error)
        }
    }

    /// The device's battery, and its name as it is now.
    func read(at timestamp: Date = .now) throws(FetchError) -> (reading: BatteryReading, name: String) {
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
        let battery = try entry(relay, "AppleSmartBattery")
        let pack = try entry(relay, "AppleSmartBatteryPack")
        do {
            let reading = try BatteryReading(
                battery: battery, pack: pack, osVersion: values[1], osBuild: values[2], timestamp: timestamp)
            return (reading, values[0])
        } catch {
            throw .decoding(error)
        }
    }

    private func pairRecordResult() -> Int32 {
        var data: UnsafeMutablePointer<CChar>?
        var size: UInt32 = 0
        let result = usbmuxd_read_pair_record(udid, &data, &size)
        free(data)
        return result
    }

    /// Over USB when the device is on both USB and Wi-Fi, the library's default.
    private func open() throws(FetchError) -> idevice_t {
        var device: idevice_t?
        let options = idevice_options(IDEVICE_LOOKUP_USBMUX.rawValue | IDEVICE_LOOKUP_NETWORK.rawValue)
        let result = idevice_new_with_options(&device, udid, options)
        guard result == IDEVICE_E_SUCCESS, let device else { throw .idevice(result.rawValue) }
        return device
    }

    /// The string values of the given lockdown keys, in order. A missing or non-string value fails with its key.
    private func lockdownValues(_ device: idevice_t, _ keys: [String]) throws(FetchError) -> [String] {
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
            guard let text else { throw FetchError(reason: .failed, code: key) }
            defer { plist_mem_free(text) }
            values.append(String(cString: text))
        }
        return values
    }

    /// The entry's properties as binary property list data, as the Mac collector hands them over.
    private func entry(_ relay: diagnostics_relay_client_t, _ name: String) throws(FetchError) -> Data {
        var result: plist_t?
        let queried = diagnostics_relay_query_ioregistry_entry(relay, name, "", &result)
        guard queried == DIAGNOSTICS_RELAY_E_SUCCESS, let result else { throw .diagnosticsRelay(queried.rawValue) }
        defer { plist_free(result) }
        guard let properties = plist_dict_get_item(result, "IORegistry") else { throw FetchError(reason: .failed, code: name) }
        var bytes: UnsafeMutablePointer<CChar>?
        var length: UInt32 = 0
        guard plist_to_bin(properties, &bytes, &length) == PLIST_ERR_SUCCESS, let bytes else {
            throw FetchError(reason: .failed, code: "plist")
        }
        defer { plist_mem_free(bytes) }
        return Data(bytes: bytes, count: Int(length))
    }
}
