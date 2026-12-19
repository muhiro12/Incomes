import SwiftUI

struct IncomesSheetForm<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        #if os(macOS)
        Form(content: content)
        #else
        List(content: content)
        #endif
    }
}
