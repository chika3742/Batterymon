import Foundation
import MobileDeviceConnector

/// A failed fetch. The warning icon's help text is the reason followed by the code, as in 取得できませんでした（CycleCount）.
nonisolated struct FetchError: Error, Equatable {
    nonisolated enum Reason: Equatable {
        case untrusted   // この Mac を信頼していません
        case noResponse  // 応答がありません
        case failed      // 取得できませんでした
    }

    let reason: Reason
    /// The failing call's library and return value, a key path, or the name of a missing entry.
    let code: String

    static func iokit(_ result: kern_return_t) -> FetchError {
        FetchError(reason: .failed, code: "IOKit " + String(format: "0x%08x", UInt32(bitPattern: result)))
    }

    /// No pair record: the device does not trust this Mac, and it is not fetched.
    static func usbmuxd(_ result: Int32) -> FetchError {
        FetchError(reason: .untrusted, code: "usbmuxd \(result)")
    }

    static func idevice(_ result: Int32) -> FetchError {
        FetchError(reason: .failed, code: "idevice \(result)")
    }

    /// The host ID and pair record errors mean the device does not trust this Mac; -7 means it did not answer.
    static func lockdown(_ result: Int32) -> FetchError {
        let reason: Reason = switch result {
        case -20, -21, -29, -31: .untrusted  // MISSING_HOST_ID, INVALID_HOST_ID, MISSING_PAIR_RECORD, INVALID_PAIR_RECORD
        case -7: .noResponse                 // RECEIVE_TIMEOUT
        default: .failed
        }
        return FetchError(reason: reason, code: "lockdown \(result)")
    }

    static func diagnosticsRelay(_ result: Int32) -> FetchError {
        FetchError(reason: .failed, code: "diagnostics_relay \(result)")
    }

    /// The warning icon's help text.
    var message: String {
        switch reason {
        case .untrusted: String(localized: "この Mac を信頼していません（\(code)）")
        case .noResponse: String(localized: "応答がありません（\(code)）")
        case .failed: String(localized: "取得できませんでした（\(code)）")
        }
    }

    /// A missing or mistyped key gives its path; data that is no dictionary at all gives "plist".
    static func decoding(_ error: any Error) -> FetchError {
        FetchError(reason: .failed, code: (error as? DecodingError)?.keyPath ?? "plist")
    }
}

// In an extension, so that the memberwise initializer stays.
nonisolated extension FetchError {
    /// A failed call in MobileDeviceConnector; a missing value fails with its name.
    init(_ error: ConnectorError) {
        self = switch error {
        case .usbmuxd(let result): .usbmuxd(result)
        case .idevice(let result): .idevice(result)
        case .lockdown(let result): .lockdown(result)
        case .diagnosticsRelay(let result): .diagnosticsRelay(result)
        case .missing(let name): FetchError(reason: .failed, code: name)
        }
    }
}
