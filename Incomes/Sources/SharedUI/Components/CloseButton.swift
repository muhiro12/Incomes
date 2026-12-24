import SwiftUI

struct CloseButton: View {
    @Environment(\.dismiss)
    private var dismiss

    #if os(macOS)
    @Environment(\.incomesSheetDismiss)
    private var sheetDismiss
    #endif

    var body: some View {
        Button(role: .cancel) {
            #if os(macOS)
            (sheetDismiss ?? dismiss)()
            #else
            dismiss()
            #endif
        } label: {
            CloseButtonLabel()
        }
        .accessibilityLabel(Text("Close"))
        .accessibilityHint(Text("Dismisses the current screen."))
    }
}

#Preview {
    NavigationStack {
        List {
            CloseButton()
        }
        .toolbar {
            ToolbarItem {
                CloseButton()
            }
        }
    }
}
