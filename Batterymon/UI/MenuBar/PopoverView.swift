import SwiftUI

struct PopoverView: View {
    @Environment(\.openWindow) private var openWindow
    @Environment(\.openSettings) private var openSettings

    // Placeholder buttons until step 6 lays out the popover.
    var body: some View {
        HStack {
            Button { NSApp.terminate(nil) } label: { Text(verbatim: "Quit") }
            Spacer()
            Button {
                openWindow(id: MainWindowView.id)
                // An accessory app is not activated by opening a window, so the window would stay behind.
                NSApp.activate()
            } label: { Text(verbatim: "Main window") }
            Button {
                openSettings()
                NSApp.activate()
            } label: { Text(verbatim: "Settings") }
        }
        .padding()
    }
}
