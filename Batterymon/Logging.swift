import os

/// One logger per component, under the bundle identifier. Only failures are logged, at .error, naming the call
/// and its code; UDIDs, battery serials and device names go in as .private. Each component adds its own here.
extension Logger {
    nonisolated static let macCollector = Logger(subsystem: "net.chikach.batterymon", category: "Mac collector")
    nonisolated static let iosCollector = Logger(subsystem: "net.chikach.batterymon", category: "iOS collector")
    nonisolated static let chart = Logger(subsystem: "net.chikach.batterymon", category: "Chart")
    nonisolated static let store = Logger(subsystem: "net.chikach.batterymon", category: "Store")
    nonisolated static let settings = Logger(subsystem: "net.chikach.batterymon", category: "Settings")
}
