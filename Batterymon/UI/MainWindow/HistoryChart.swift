import os
import SwiftData
import SwiftUI
import WebKit

/// The detail area's chart: the period and the series checkboxes, then Chart.js in a transparent web view.
struct HistoryChart: View {
    let udid: DeviceID

    @Environment(DeviceManager.self) private var devices
    @Environment(\.modelContext) private var context
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage(.chartRange) private var range: ChartRange
    @AppStorage(.showsHealth) private var showsHealth: Bool
    @AppStorage(.showsCycleCount) private var showsCycleCount: Bool
    @AppStorage(.showsTemperature) private var showsTemperature: Bool
    @AppStorage(.maxCapacityDefinition) private var definition: MaxCapacityDefinition
    @State private var page = WebPage()

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Picker("期間", selection: $range) {
                    Text("1か月").tag(ChartRange.oneMonth)
                    Text("3か月").tag(ChartRange.threeMonths)
                    Text("1年").tag(ChartRange.oneYear)
                    Text("全期間").tag(ChartRange.all)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
                Spacer()
                toggle("最大容量", .health, $showsHealth)
                toggle("サイクル数", .cycles, $showsCycleCount)
                toggle("温度", .temperature, $showsTemperature)
            }
            WebView(page)
                .webViewContentBackground(.hidden)
                // The detail area scrolls; the chart does not (the page itself has nothing to scroll either).
                .scrollDisabled(true)
                .frame(height: 360)
        }
        .task {
            guard page.url == nil, let url = Bundle.main.url(forResource: "charts", withExtension: "html") else { return }
            page.load(url)
        }
        // Held while the page loads, then only the latest input is sent; a reload of the page draws it again.
        .task(id: RenderKey(
            udid: udid, range: range, checked: checked, definition: definition, colorScheme: colorScheme,
            latest: devices.statuses[udid]?.reading?.timestamp, loading: page.isLoading
        )) {
            guard !page.isLoading, page.url != nil else { return }
            await render()
        }
    }

    private var checked: Set<ChartInput.Key> {
        var keys: Set<ChartInput.Key> = []
        if showsHealth { keys.insert(.health) }
        if showsCycleCount { keys.insert(.cycles) }
        if showsTemperature { keys.insert(.temperature) }
        return keys
    }

    private func toggle(_ title: LocalizedStringKey, _ key: ChartInput.Key, _ isOn: Binding<Bool>) -> some View {
        Toggle(title, isOn: isOn)
            .toggleStyle(.checkbox)
            .disabled(!isSeriesToggleEnabled(key, checked: checked))
    }

    private func render() async {
        do {
            let records = try context.fetch(FetchDescriptor<HistoryRecord>(
                predicate: #Predicate { $0.device?.udid == udid }, sortBy: [SortDescriptor(\.day)]))
            let today = Date.now.day(in: UserDefaults.standard.dayTimeZone)
            let input = ChartInput(
                records: records.map(ChartInput.Record.init), range: range, keys: checked, definition: definition,
                today: today, locale: Locale(identifier: Bundle.main.preferredLocalizations.first ?? "ja"))
            let json = String(decoding: try JSONEncoder().encode(input), as: UTF8.self)
            _ = try await page.callJavaScript("render(json)", arguments: ["json": json])
        } catch {
            let error = error as NSError
            Logger.chart.error("Rendering failed: \(error.domain, privacy: .public) \(error.code, privacy: .public)")
        }
    }
}

private struct RenderKey: Equatable {
    let udid: DeviceID
    let range: ChartRange
    let checked: Set<ChartInput.Key>
    let definition: MaxCapacityDefinition
    let colorScheme: ColorScheme
    let latest: Date?
    let loading: Bool
}
