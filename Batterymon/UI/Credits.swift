import AppKit

/// The credits of the standard About panel: the software in the app, each name a link to its license text, which
/// is copied into Contents/Resources/Licenses at build time. Drawn in the label color, so that it follows the
/// appearance.
enum Credits {
    /// Each line's names, with the license file each links to.
    private static let software: [[(name: String, file: String)]] = [
        [("libimobiledevice", "libimobiledevice"), ("libimobiledevice-glue", "libimobiledevice-glue"),
         ("libplist", "libplist"), ("libusbmuxd", "libusbmuxd")],
        [("OpenSSL", "OpenSSL")],
        [("Chart.js", "Chart.js"), ("@kurkle/color", "kurkle-color"),
         ("chartjs-adapter-date-fns", "chartjs-adapter-date-fns"), ("date-fns", "date-fns")],
    ]

    static var text: NSAttributedString {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: NSFont.smallSystemFontSize),
            .foregroundColor: NSColor.labelColor,
            .paragraphStyle: paragraph,
        ]
        let text = NSMutableAttributedString()
        func append(_ string: String, link: URL? = nil) {
            var attributes = attributes
            attributes[.link] = link
            text.append(NSAttributedString(string: string, attributes: attributes))
        }

        append(String(localized: "このアプリは次のソフトウェアを含みます。"))
        for line in software {
            append("\n")
            for (index, item) in line.enumerated() {
                if index > 0 { append("、") }
                append(item.name, link: Bundle.main.url(forResource: item.file, withExtension: "txt", subdirectory: "Licenses"))
            }
        }
        return text
    }
}
