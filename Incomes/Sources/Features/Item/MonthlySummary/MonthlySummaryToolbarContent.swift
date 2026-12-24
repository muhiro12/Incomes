import SwiftUI

@available(iOS 26.0, macOS 26.0, *)
struct MonthlySummaryToolbarContent: ToolbarContent {
    @Environment(\.locale)
    private var locale

    @LedgerItemQuery private var currentItems: [Item]

    let date: Date
    let ledgerIdentifier: LedgerIdentifier

    var body: some ToolbarContent {
        if !currentItems.isEmpty, MonthlySummaryGenerator.canGenerate(locale: locale) {
            ToolbarItem(id: "monthlySummary", placement: .incomesTrailing) {
                MonthlySummaryToolbarButton(
                    date: date,
                    currentItems: currentItems,
                    ledgerIdentifier: ledgerIdentifier
                )
                .id(date)
                .id(ledgerIdentifier)
            }
            ToolbarSpacer(.fixed, placement: .incomesTrailing)
        }
        ToolbarItem(id: "monthlySummaryCreateItem", placement: .incomesTrailing) {
            CreateItemButton(presentation: .toolbar)
        }
    }

    init(date: Date, currentItemsDescriptor: ItemFetchDescriptor, ledgerIdentifier: LedgerIdentifier) {
        self.date = date
        _currentItems = .init(currentItemsDescriptor)
        self.ledgerIdentifier = ledgerIdentifier
    }
}
