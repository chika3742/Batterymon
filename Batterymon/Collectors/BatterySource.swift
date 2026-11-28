/// The UDID of an iPhone or iPad, or the Mac's hardware UUID (IOPlatformUUID).
typealias DeviceID = String

/// Fetches one device's battery. Fetches run off the main actor.
nonisolated protocol BatterySource: Sendable {
    @concurrent func fetch(_ id: DeviceID) async throws(FetchError) -> BatteryReading
}
