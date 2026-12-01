import SwiftUI

/// The Mac's system power, or a dash before the first fetch and while fetches fail. Being the one view that exists
/// from launch on, it also opens the main window when the app delegate asks for it.
struct MenuBarLabel: View {
    @Environment(DeviceManager.self) private var devices
    @Environment(\.openWindow) private var openWindow
    let app: AppDelegate

    var body: some View {
        Group {
            if let reading = devices.currentMacReading {
                Text("\((Decimal(reading.systemPower) / 1000).oneDecimal) W")
            } else {
                Text(verbatim: "– W")
            }
        }
        .onChange(of: app.opensMainWindow, initial: true) {
            guard app.opensMainWindow else { return }
            app.opensMainWindow = false
            MainWindowView.open(with: openWindow)
        }
    }
}
