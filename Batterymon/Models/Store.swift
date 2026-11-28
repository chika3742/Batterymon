import Foundation
import SwiftData

enum Store {
    static let schema = Schema([Device.self, HistoryRecord.self, TemperatureSample.self, BlacklistedDevice.self])

    /// Opens ~/Library/Application Support/net.chikach.batterymon/Batterymon.store, creating it on first launch,
    /// or an empty store in memory for tests and previews.
    static func makeContainer(inMemory: Bool) -> ModelContainer {
        do {
            if inMemory {
                return try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, isStoredInMemoryOnly: true))
            }
            let folder = URL.applicationSupportDirectory.appending(path: "net.chikach.batterymon", directoryHint: .isDirectory)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let configuration = ModelConfiguration(schema: schema, url: folder.appending(path: "Batterymon.store"))
            return try ModelContainer(for: schema, configurations: configuration)
        } catch {
            // Running on without the store would lose history unnoticed; the crash log keeps the error.
            fatalError("Could not open the SwiftData store: \(error)")
        }
    }
}
