import SwiftUI

enum IncomesPasteboardWriter {
    static func copy(
        _ text: String
    ) {
        #if os(macOS)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        #else
        UIPasteboard.general.string = text
        #endif
        Haptic.success.impact()
    }

    static func copy(
        _ url: URL
    ) {
        copy(url.absoluteString)
    }
}
