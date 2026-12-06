import SwiftUI

struct DataImportResultSection: View {
    let result: ItemImportResult
    let chooseAnotherFile: () -> Void

    var body: some View {
        Section("Import complete") {
            LabeledContent("Added items") {
                Text(result.addedCount, format: .number)
            }
            LabeledContent("Removed items") {
                Text(result.removedCount, format: .number)
            }
            if result.changedLedgerCount > 0 {
                LabeledContent("Updated ledgers") {
                    Text(result.changedLedgerCount, format: .number)
                }
            }
        }

        Section {
            Button("Import another file", action: chooseAnotherFile)
        }
    }
}
