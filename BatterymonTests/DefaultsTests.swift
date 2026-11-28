import SwiftUI
import Testing
@testable import Batterymon

struct DefaultsTests {
    // The test host registers the initial values at launch. A missing or mistyped one stops the run here;
    // the values themselves are not checked, because wrappedValue returns what the real app has saved.
    @Test func everySettingHasARegisteredInitialValue() {
        _ = AppStorage<MaxCapacityDefinition>(.maxCapacityDefinition)
        _ = AppStorage<ChartRange>(.chartRange)
        _ = AppStorage<Bool>(.showsHealth)
        _ = AppStorage<Bool>(.showsCycleCount)
        _ = AppStorage<Bool>(.showsTemperature)
    }
}
