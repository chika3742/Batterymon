import SwiftUI

struct MainWindowView: View {
    static let id = "main"

    var body: some View {
        // Placeholder until step 6 adds the sidebar and detail area.
        Text(verbatim: "Main window")
            .padding()
            // LSUIElement starts the app without a Dock icon; it is shown only while this window exists.
            .onAppear {
                NSApp.setActivationPolicy(.regular)
                RefreshController.shared.mainWindowChanged(visible: true)
            }
            .onDisappear {
                NSApp.setActivationPolicy(.accessory)
                RefreshController.shared.mainWindowChanged(visible: false)
            }
    }
}
