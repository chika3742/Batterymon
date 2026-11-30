import Foundation
import IOKit
import MobileDeviceConnector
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

    @Test func lockdownCodesGiveTheirReason() {
        #expect(FetchError.lockdown(-21) == FetchError(reason: .untrusted, code: "lockdown -21"))  // INVALID_HOST_ID
        #expect(FetchError.lockdown(-29).reason == .untrusted)  // MISSING_PAIR_RECORD
        #expect(FetchError.lockdown(-7) == FetchError(reason: .noResponse, code: "lockdown -7"))  // RECEIVE_TIMEOUT
        #expect(FetchError.lockdown(-8) == FetchError(reason: .failed, code: "lockdown -8"))  // MUX_ERROR
        #expect(FetchError.usbmuxd(-2) == FetchError(reason: .untrusted, code: "usbmuxd -2"))
    }

    @Test func onlyIPhonesAndIPadsHaveAKind() {
        #expect(DeviceKind(deviceClass: "iPhone") == .iPhone)
        #expect(DeviceKind(deviceClass: "iPad") == .iPad)
        #expect(DeviceKind(deviceClass: "AppleTV") == nil)
        #expect(DeviceKind(deviceClass: "Watch") == nil)
    }

    @Test func connectorErrorsKeepTheirLibraryAndCode() {
        #expect(FetchError(ConnectorError.usbmuxd(-2)) == .usbmuxd(-2))
        #expect(FetchError(ConnectorError.idevice(-3)) == .idevice(-3))
        #expect(FetchError(ConnectorError.lockdown(-21)) == FetchError(reason: .untrusted, code: "lockdown -21"))
        #expect(FetchError(ConnectorError.diagnosticsRelay(-1)) == .diagnosticsRelay(-1))
        #expect(FetchError(ConnectorError.missing("DeviceName")) == FetchError(reason: .failed, code: "DeviceName"))
    }

    @Test func otherDeviceClassesAreIgnored() {
        #expect(IOSIdentity(.device(deviceClass: "iPad", name: "iPad")) == .device(kind: .iPad, name: "iPad"))
        #expect(IOSIdentity(.device(deviceClass: "Watch", name: "Watch")) == .other)
        #expect(IOSIdentity(.unpaired) == .unpaired)
        #expect(IOSIdentity(.failed(.lockdown(-7))) == .failed(.lockdown(-7)))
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
