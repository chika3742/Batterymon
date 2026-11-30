import AppKit
import Testing
@testable import Batterymon

@MainActor struct AppDelegateTests {
    // Asked through SwiftUI's own delegate, which answers for the app.
    @Test func closingTheLastWindowKeepsTheAppRunning() {
        #expect(NSApp.delegate?.applicationShouldTerminateAfterLastWindowClosed?(NSApp) == false)
    }
}
