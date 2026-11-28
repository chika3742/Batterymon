import Foundation
import SwiftData

/// A deleted iPhone or iPad, which is never added or queried again until re-added in Settings.
@Model final class BlacklistedDevice {
    @Attribute(.unique) var udid: String
    var blacklistedAt: Date

    init(udid: String, blacklistedAt: Date) {
        self.udid = udid
        self.blacklistedAt = blacklistedAt
    }
}
