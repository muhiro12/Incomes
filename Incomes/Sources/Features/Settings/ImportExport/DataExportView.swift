import SwiftData
import SwiftUI

struct DataExportView: View {
    @Query(.allLedgerItems())
    private var items: [Item]

    var body: some View {
        let overview = ItemExportOperations.overview(items: items)

        Form {
            DataExportSummarySection(overview: overview)
            Section {
                DataExportButton(title: "Export")
                if overview.totalCount == 0 {
                    Text("No items to export.")
                }
            } footer: {
                Text(
                    """
                    When moving to another device, import the file soon after export. \
                    Future versions of Incomes may not support older file formats.
                    """
                )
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
