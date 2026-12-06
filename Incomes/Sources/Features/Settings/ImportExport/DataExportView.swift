import SwiftData
import SwiftUI

struct DataExportView: View {
    @Query(.allLedgerItems())
    private var items: [Item]
    @Query(.tags(.typeIs(.ledger)))
    private var ledgerTags: [Tag]

    var body: some View {
        let overview = ItemExportOperations.overview(items: items)

        Form {
            DataExportSummarySection(overview: overview, additionalLedgerCount: ledgerTags.count)
            Section {
                DataExportButton(title: "Export", items: items, hasAdditionalLedgers: !ledgerTags.isEmpty)
            } footer: {
                VStack(alignment: .leading) {
                    if items.isEmpty, ledgerTags.isEmpty {
                        Text("No items to export.")
                    }
                    Text(
                        """
                        When moving to another device, import the file soon after export. \
                        Future versions of Incomes may not support older file formats.
                        """
                    )
                }
            }
        }
        .navigationTitle("Export data")
    }
}

#Preview(traits: .modifier(IncomesSampleData())) {
    NavigationStack {
        DataExportView()
    }
}
