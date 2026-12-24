import SwiftUI

struct ListItemButtonLabel: View {
    @Environment(\.dynamicTypeSize)
    private var dynamicTypeSize
    @Environment(\.incomesUsesCompactWidth)
    private var usesCompactWidth

    var body: some View {
        Group {
            if !usesCompactWidth, !dynamicTypeSize.isAccessibilitySize {
                ViewThatFits(in: .horizontal) {
                    WideListItem()
                    NarrowListItem()
                }
            } else {
                NarrowListItem()
            }
        }
        .frame(maxWidth: .infinity, minHeight: IncomesLedgerLayout.itemMinimumHeight, alignment: .leading)
        .contentShape(.rect)
    }
}
