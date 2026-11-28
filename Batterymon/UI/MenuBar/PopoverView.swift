import SwiftUI

/// The window under the menu bar item: a top row, one card per device, and a bottom row. It grows with the cards
/// up to half the screen's height; beyond that only the cards scroll.
struct PopoverView: View {
    @Environment(\.openWindow) private var openWindow
    @Environment(\.openSettings) private var openSettings
    @Environment(DeviceManager.self) private var devices
    @State private var topRowHeight = 0.0
    @State private var cardsHeight = 0.0
    @State private var bottomRowHeight = 0.0

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Batterymon")
                    .font(.headline)
                Spacer()
                // shortcut: no iPhone or iPad is online before the iOS collector exists; step 7 adds the condition.
                Button("再読み込み", systemImage: "arrow.clockwise") {}
                    .labelStyle(.iconOnly)
                    .disabled(true)
            }
            .padding([.horizontal, .top], 12)
            .padding(.bottom, 8)
            .onGeometryChange(for: Double.self) { $0.size.height } action: { topRowHeight = $0 }

            ScrollView {
                VStack(spacing: 8) {
                    // The Mac's card has no name line: it is always the first.
                    DeviceCard(reading: devices.currentMacReading)
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 12)
                .onGeometryChange(for: Double.self) { $0.size.height } action: { cardsHeight = $0 }
            }
            .frame(height: min(cardsHeight, maxHeight - topRowHeight - bottomRowHeight))

            Divider()
            HStack {
                Button("終了") { NSApp.terminate(nil) }
                Spacer()
                Button("設定", systemImage: "gearshape") {
                    openSettings()
                    NSApp.activate()
                }
                Button("メインウィンドウ", systemImage: "interface.window") {
                    openWindow(id: MainWindowView.id)
                    // An accessory app is not activated by opening a window, so the window would stay behind.
                    NSApp.activate()
                }
            }
            .labelStyle(.iconOnly)
            .padding([.horizontal, .bottom], 12)
            .padding(.top, 8)
            .onGeometryChange(for: Double.self) { $0.size.height } action: { bottomRowHeight = $0 }
        }
        .buttonStyle(.borderless)
        .frame(width: 260)
    }

    private var maxHeight: Double {
        (NSScreen.main?.frame.height ?? 900) / 2
    }
}

#if DEBUG
#Preview("Mac") {
    PopoverView().environment(DeviceManager.preview(.success(.preview)))
}

#Preview("Mac failing") {
    PopoverView().environment(DeviceManager.preview(.failure(FetchError(reason: .failed, code: "CycleCount"))))
}
#endif
