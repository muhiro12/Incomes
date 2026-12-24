import SwiftUI

#if os(macOS)
private struct IncomesMacSheet<Sizing: PresentationSizing>: ViewModifier {
    @Environment(\.dismiss)
    private var dismiss

    let sizing: Sizing

    func body(content: Content) -> some View {
        // Capture the sheet's dismissal before NavigationStack installs its own action.
        content
            .environment(\.incomesSheetDismiss, dismiss)
            .presentationSizing(sizing)
            .formStyle(.grouped)
    }
}

extension EnvironmentValues {
    @Entry var incomesSheetDismiss: DismissAction?
}
#else
private extension CGFloat {
    static let incomesSheetCornerRadius: CGFloat = 24
}
#endif

extension View {
    func incomesEditorPresentation() -> some View {
        #if os(macOS)
        incomesSheetPresentation(sizing: .page)
        #else
        incomesSheetPresentation()
        #endif
    }

    #if os(macOS)
    func incomesSheetPresentation(sizing: some PresentationSizing = .form) -> some View {
        // Automatic sizing fits the height of a macOS sheet to its content, collapsing scrollable lists.
        modifier(IncomesMacSheet(sizing: sizing))
    }
    #else
    @ViewBuilder
    func incomesSheetPresentation() -> some View {
        if #available(iOS 26.0, *) {
            presentationDragIndicator(.visible)
        } else {
            presentationDragIndicator(.visible)
                .presentationCornerRadius(.incomesSheetCornerRadius)
        }
    }
    #endif
}
