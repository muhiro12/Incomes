import SwiftData
import SwiftUI

struct DataImportExportFirstSection: View {
    @Query(.allLedgerItems())
    private var items: [Item]
    @Query(.tags(.typeIs(.ledger)))
    private var ledgerTags: [Tag]

    var body: some View {
        Section {
            DataExportButton(title: "Export current data", items: items, hasAdditionalLedgers: !ledgerTags.isEmpty)
        } header: {
            Text("Before importing")
        } footer: {
            Text("Export your current data first so you can restore it if the result is not what you expect.")
        }
    }
}
