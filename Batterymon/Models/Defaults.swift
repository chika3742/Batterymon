import Foundation
import SwiftUI

/// UserDefaults keys. Views read and write them with `@AppStorage(.chartRange)`, starting from the registered value.
enum DefaultsKey: String {
    case maxCapacityDefinition  // MaxCapacityDefinition
    case dayTimeZone            // time zone identifier, saved at first launch
    case selectedDeviceUDID     // Device.udid
    case chartRange             // ChartRange
    case showsHealth
    case showsCycleCount
    case showsTemperature
}

extension UserDefaults {
    /// The only place that holds the settings' initial values. Run at every launch, before any view is made.
    func registerInitialValues() {
        register(defaults: [
            DefaultsKey.maxCapacityDefinition.rawValue: MaxCapacityDefinition.nominal.rawValue,
            DefaultsKey.chartRange.rawValue: ChartRange.oneMonth.rawValue,
            DefaultsKey.showsHealth.rawValue: true,
            DefaultsKey.showsCycleCount.rawValue: true,
            DefaultsKey.showsTemperature.rawValue: false,
        ])
    }

    /// Day boundaries keep the time zone of the first launch, so it is saved once and never changed.
    func saveDayTimeZoneIfNeeded() {
        if string(forKey: DefaultsKey.dayTimeZone.rawValue) == nil {
            set(TimeZone.current.identifier, forKey: DefaultsKey.dayTimeZone.rawValue)
        }
    }

    /// The time zone saved at first launch. A missing or unknown identifier stops the app, as a broken setting does.
    var dayTimeZone: TimeZone {
        TimeZone(identifier: string(forKey: DefaultsKey.dayTimeZone.rawValue)!)!
    }

    /// The registered value alone: a saved value may not convert (a hand-edited plist), and AppStorage then needs this one.
    fileprivate func registeredValue(_ key: DefaultsKey) -> Any? {
        volatileDomain(forName: UserDefaults.registrationDomain)[key.rawValue]
    }
}

// These stop the app when a key has no registered value of the right type, rather than show a wrong setting.
extension AppStorage where Value == Bool {
    init(_ key: DefaultsKey) {
        self.init(wrappedValue: UserDefaults.standard.registeredValue(key) as! Bool, key.rawValue)
    }
}

extension AppStorage where Value: RawRepresentable, Value.RawValue == String {
    init(_ key: DefaultsKey) {
        self.init(wrappedValue: Value(rawValue: UserDefaults.standard.registeredValue(key) as! String)!, key.rawValue)
    }
}

enum MaxCapacityDefinition: String {
    case nominal, raw
}

enum ChartRange: String {
    case oneMonth = "1m", threeMonths = "3m", oneYear = "1y", all
}
