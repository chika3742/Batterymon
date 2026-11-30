/// A failed call into libusbmuxd or libimobiledevice, with the call's return value, or a value that is missing or
/// not of the expected type.
@frozen public enum ConnectorError: Error, Equatable, Sendable {
    case usbmuxd(Int32)
    case idevice(Int32)
    case lockdown(Int32)
    case diagnosticsRelay(Int32)
    /// A lockdown key, an IORegistry entry, or "plist" when an entry could not be converted.
    case missing(String)
}
