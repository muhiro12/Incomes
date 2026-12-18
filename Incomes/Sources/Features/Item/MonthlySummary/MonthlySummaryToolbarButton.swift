import SwiftUI

@available(iOS 26.0, macOS 26.0, *)
struct MonthlySummaryToolbarButton: View {
    @State private var cachedSummary: MonthlySummarySection.CachedSummary?
    @State private var isPopoverPresented = false

    let date: Date
    let currentItems: [Item]
    let ledgerIdentifier: LedgerIdentifier

    var body: some View {
        Button {
            isPopoverPresented = true
        } label: {
            Label("Monthly Summary", systemImage: "sparkles")
        }
        .accessibilityLabel(Text("Monthly Summary"))
        .popover(isPresented: $isPopoverPresented, arrowEdge: .top) {
            MonthlySummarySection(
                date: date,
                currentItems: currentItems,
                ledgerIdentifier: ledgerIdentifier,
                cachedSummary: $cachedSummary
            )
            .presentationCompactAdaptation(.popover)
        }
    }
}
