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
        // Ten seconds is close enough for the ages and for enabling the reload button a minute after a fetch.
        TimelineView(.periodic(from: .now, by: 10)) { context in
            content(now: context.date)
        }
    }

    private func content(now: Date) -> some View {
        VStack(spacing: 0) {
            HStack {
                Text("Batterymon")
                    .font(.headline)
                Spacer()
                Button("再読み込み", systemImage: "arrow.clockwise") { RefreshController.shared.reload() }
                    .labelStyle(.iconOnly)
                    .disabled(!devices.canReload(at: now))
            }
            .padding([.horizontal, .top], 12)
            .padding(.bottom, 8)
            .onGeometryChange(for: Double.self) { $0.size.height } action: { topRowHeight = $0 }

            ScrollView {
                VStack(spacing: 12) {
                    // The Mac's card has no name line: it is always the first.
                    DeviceCard(values: devices.currentMacReading.map(DeviceValues.init))
                    // A line between the Mac and the iPhones and iPads; space alone between those.
                    if !devices.externalDevices.isEmpty { Divider() }
                    ForEach(devices.externalDevices) { device in
                        VStack(alignment: .leading, spacing: 8) {
                            CardHeader(device: device, now: now)
                            DeviceCard(values: devices.values(device.udid))
                        }
                        .padding(.bottom, 8)
                    }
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
                    // An accessory app is not activated by opening a window, and the popover keeps the key focus,
                    // so the window would stay inactive. It exists once this turn of the run loop is over.
                    NSApp.activate()
                    DispatchQueue.main.async {
                        NSApp.windows.first { $0.identifier?.rawValue == MainWindowView.id }?.makeKeyAndOrderFront(nil)
                    }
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

/// An iPhone or iPad card's first line: its name with the warning or offline icon, and the age of its values.
private struct CardHeader: View {
    @Environment(DeviceManager.self) private var devices
    let device: Device
    let now: Date

    var body: some View {
        HStack(spacing: 4) {
            Text(verbatim: device.name ?? "")
                .font(.headline)
                .lineLimit(1)
            DeviceStateIcon(udid: device.udid)
            Spacer()
            if let values = devices.values(device.udid) {
                HStack(spacing: 3) {
                    Image(systemName: "clock.arrow.circlepath")
                    Text(ageText(since: values.timestamp, now: now))
                        .monospacedDigit()
                }
                .foregroundStyle(.secondary)
            }
        }
    }
}

#if DEBUG
#Preview("Mac") {
    PopoverView().environment(DeviceManager.preview(.success(.preview)))
}

#Preview("iPhone and iPad") {
    PopoverView().environment(DeviceManager.preview(.success(.preview), withExternalDevices: true))
}

#Preview("Mac failing") {
    PopoverView().environment(DeviceManager.preview(.failure(FetchError(reason: .failed, code: "CycleCount"))))
}
#endif
