import SwiftUI

struct DataImportChangeGroupSection: View {
    let fileCode: String?
    let currentCode: String
    let group: ItemImportDifference.ChangeGroup
    @Binding var resolution: ItemImportMergeDecisions.Resolution

    var body: some View {
        Section {
            Picker("Resolution", selection: $resolution) {
                Text("Keep current")
                    .tag(ItemImportMergeDecisions.Resolution.keepCurrent)
                Text("Use file")
                    .tag(ItemImportMergeDecisions.Resolution.useFile)
                Text("Keep both")
                    .tag(ItemImportMergeDecisions.Resolution.keepBoth)
            }
            .pickerStyle(.segmented)
            ForEach(Array(group.storeItems.enumerated()), id: \.offset) { _, storeItem in
                DataImportItemRow(
                    item: storeItem.item,
                    currencyCode: currentCode,
                    source: "Current",
                    showsPriority: showsPriority
                )
            }
            ForEach(Array(group.fileItems.enumerated()), id: \.offset) { _, item in
                DataImportItemRow(
                    item: item,
                    currencyCode: fileCode,
                    source: "In file",
                    showsPriority: showsPriority
                )
            }
        } header: {
            VStack(alignment: .leading) {
                Text(verbatim: headerText)
                DataImportLedgerLabel(identifier: group.id.ledgerIdentifier)
            }
        }
    }
}

private extension DataImportChangeGroupSection {
    var showsPriority: Bool {
        Set((group.fileItems + group.storeItems.map(\.item)).map(\.priority)).count > 1
    }

    var headerText: String {
        let content = group.id.content.isEmpty ? String(localized: "No description") : group.id.content
        guard let localDate = group.fileItems.first?.localDate else {
            return content
        }
        return localDate.formatted(.dateTime.year().month().day()) + " " + content
    }
}
