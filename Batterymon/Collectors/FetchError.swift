import Foundation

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
