import AppKit
import Testing
@testable import Batterymon

@MainActor struct AppDelegateTests {
    // Asked through SwiftUI's own delegate, which answers for the app.
    @Test func closingTheLastWindowKeepsTheAppRunning() {
        #expect(NSApp.delegate?.applicationShouldTerminateAfterLastWindowClosed?(NSApp) == false)
    }

    // Read from the built app, which Xcode runs to host the tests.
    @Test func theLoginAgentRunsTheAppWithTheLoginArgument() throws {
        let agent = try #require(NSDictionary(
            contentsOf: Bundle.main.bundleURL.appending(path: "Contents/Library/LaunchAgents/net.chikach.batterymon.login.plist")
        ))
        #expect(agent["BundleProgram"] as? String == "Contents/MacOS/\(Bundle.main.executableURL!.lastPathComponent)")
        #expect((agent["ProgramArguments"] as? [String])?.contains(AppDelegate.loginArgument) == true)
    }
}
