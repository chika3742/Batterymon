import Foundation
import IOKit
import os
import SystemConfiguration

/// Reads the Mac's own battery through IOKit: the IOPMPowerSource service (AppleSmartBattery) and its
/// AppleSmartBatteryPack child.
nonisolated struct MacCollector {
    func read(at timestamp: Date = .now) throws(FetchError) -> BatteryReading {
        let battery = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPMPowerSource"))
        guard battery != IO_OBJECT_NULL else {
            throw Self.failure(FetchError(reason: .failed, code: "AppleSmartBattery"), in: "IOServiceGetMatchingService")
        }
        defer { IOObjectRelease(battery) }
        let pack = try Self.child(of: battery, conformingTo: "AppleSmartBatteryPack")
        defer { IOObjectRelease(pack) }

        let batteryData = try Self.properties(of: battery)
        let packData = try Self.properties(of: pack)
        let osBuild = try Self.osBuild()
        do {
            return try BatteryReading(
                battery: batteryData, pack: packData,
                osVersion: Self.versionString(ProcessInfo.processInfo.operatingSystemVersion), osBuild: osBuild,
                timestamp: timestamp)
        } catch {
            throw Self.failure(.decoding(error), in: "PropertyListDecoder")
        }
    }

    /// The name in System Settings > General > About, read each time it is shown.
    func computerName() -> String? {
        SCDynamicStoreCopyComputerName(nil, nil) as String?
    }

    /// The Mac's DeviceID.
    static func hardwareUUID() -> DeviceID? {
        let platform = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPlatformExpertDevice"))
        guard platform != IO_OBJECT_NULL else {
            Logger.macCollector.error("IOServiceGetMatchingService failed: IOPlatformExpertDevice")
            return nil
        }
        defer { IOObjectRelease(platform) }
        guard let uuid = IORegistryEntryCreateCFProperty(platform, "IOPlatformUUID" as CFString, kCFAllocatorDefault, 0)?
            .takeRetainedValue() as? String
        else {
            Logger.macCollector.error("IORegistryEntryCreateCFProperty failed: IOPlatformUUID")
            return nil
        }
        return uuid
    }

    /// "27.2" or "27.2.1", without a trailing .0, as iPhone and iPad report their version.
    static func versionString(_ version: OperatingSystemVersion) -> String {
        let majorMinor = "\(version.majorVersion).\(version.minorVersion)"
        return version.patchVersion == 0 ? majorMinor : "\(majorMinor).\(version.patchVersion)"
    }

    private static func failure(_ error: FetchError, in call: String) -> FetchError {
        Logger.macCollector.error("\(call, privacy: .public) failed: \(error.code, privacy: .public)")
        return error
    }

    // AppleSmartBattery has other children too (AppleChargerData), so the pack is found by class.
    private static func child(of entry: io_registry_entry_t, conformingTo className: String) throws(FetchError) -> io_registry_entry_t {
        var iterator = io_iterator_t()
        let result = IORegistryEntryGetChildIterator(entry, kIOServicePlane, &iterator)
        guard result == KERN_SUCCESS else { throw failure(.iokit(result), in: "IORegistryEntryGetChildIterator") }
        defer { IOObjectRelease(iterator) }
        while case let child = IOIteratorNext(iterator), child != IO_OBJECT_NULL {
            if IOObjectConformsTo(child, className) != 0 { return child }
            IOObjectRelease(child)
        }
        throw failure(FetchError(reason: .failed, code: className), in: "IORegistryEntryGetChildIterator")
    }

    /// The entry's properties as property list data, the form the parser takes.
    private static func properties(of entry: io_registry_entry_t) throws(FetchError) -> Data {
        var properties: Unmanaged<CFMutableDictionary>?
        let result = IORegistryEntryCreateCFProperties(entry, &properties, kCFAllocatorDefault, 0)
        guard result == KERN_SUCCESS, let properties = properties?.takeRetainedValue() else {
            throw failure(.iokit(result), in: "IORegistryEntryCreateCFProperties")
        }
        do {
            return try PropertyListSerialization.data(fromPropertyList: properties, format: .binary, options: 0)
        } catch {
            throw failure(FetchError(reason: .failed, code: "plist"), in: "PropertyListSerialization")
        }
    }

    private static func osBuild() throws(FetchError) -> String {
        var size = 0
        guard sysctlbyname("kern.osversion", nil, &size, nil, 0) == 0 else {
            throw failure(FetchError(reason: .failed, code: "kern.osversion"), in: "sysctlbyname")
        }
        var buffer = [CChar](repeating: 0, count: size)
        guard sysctlbyname("kern.osversion", &buffer, &size, nil, 0) == 0 else {
            throw failure(FetchError(reason: .failed, code: "kern.osversion"), in: "sysctlbyname")
        }
        return buffer.withUnsafeBufferPointer { String(cString: $0.baseAddress!) }
    }
}

extension MacCollector: BatterySource {
    /// The Mac has one battery, so the ID goes unused.
    @concurrent func fetch(_ id: DeviceID) async throws(FetchError) -> BatteryReading {
        try read()
    }
}
