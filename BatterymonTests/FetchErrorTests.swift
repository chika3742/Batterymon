import Foundation
import IOKit
import Testing
@testable import Batterymon

struct FetchErrorTests {
    @Test func iokitCodeIsHex() {
        #expect(FetchError.iokit(kIOReturnNotFound) == FetchError(reason: .failed, code: "IOKit 0xe00002f0"))
        #expect(FetchError.iokit(KERN_INVALID_ARGUMENT).code == "IOKit 0x00000004")
    }

    @Test func decodingCodeIsTheKeyPath() {
        let missing = DecodingError.keyNotFound(
            AnyCodingKey("CycleCount"), .init(codingPath: [], debugDescription: ""))
        #expect(FetchError.decoding(missing) == FetchError(reason: .failed, code: "CycleCount"))
        let notADictionary = DecodingError.typeMismatch([String: Any].self, .init(codingPath: [], debugDescription: ""))
        #expect(FetchError.decoding(notADictionary).code == "plist")
    }

    @Test func messageIsTheReasonFollowedByTheCode() {
        #expect(FetchError(reason: .untrusted, code: "lockdown -21").message == "この Mac を信頼していません（lockdown -21）")
        #expect(FetchError(reason: .noResponse, code: "lockdown -7").message == "応答がありません（lockdown -7）")
        #expect(FetchError(reason: .failed, code: "CycleCount").message == "取得できませんでした（CycleCount）")
    }

    @Test func versionOmitsATrailingZero() {
        #expect(MacCollector.versionString(OperatingSystemVersion(majorVersion: 27, minorVersion: 2, patchVersion: 0)) == "27.2")
        #expect(MacCollector.versionString(OperatingSystemVersion(majorVersion: 27, minorVersion: 2, patchVersion: 1)) == "27.2.1")
    }
}

private struct AnyCodingKey: CodingKey {
    let stringValue: String
    let intValue: Int? = nil
    init(_ string: String) { stringValue = string }
    init?(stringValue: String) { self.stringValue = stringValue }
    init?(intValue: Int) { nil }
}
