import IncomesLibrary
import SwiftUI

struct ShareItemPreview: View {
    let draft: SharedItemDraft
    let source: String
    let availableLedgers: [LedgerRecord]
    @Binding var ledgerIdentifier: LedgerIdentifier?
    let edit: () -> Void

    var body: some View {
        Form {
            ledgerSection
            Section {
                Text(verbatim: draft.content)
                    .font(.headline)
                LabeledContent("Date", value: draft.date.formatted(date: .abbreviated, time: .omitted))
                LabeledContent("Income", value: draft.incomeText)
                LabeledContent("Outgo", value: draft.outgoText)
                LabeledContent("Category", value: draft.category)
                Button("Edit", action: edit)
                    .accessibilityIdentifier("SharedItemEdit")
            }
            if draft.hasUnspecifiedDate || draft.hasUnspecifiedAmount {
                Section("Review") {
                    if draft.hasUnspecifiedDate {
                        Text("Review the date; none was found in the source.")
                    }
                    if draft.hasUnspecifiedAmount {
                        Text("Review the amount and payment direction.")
                    }
                }
            }
            Section {
                DisclosureGroup("Source Text") {
                    Text(verbatim: source)
                        .textSelection(.enabled)
                }
            }
        }
    }

    private var ledgerSection: some View {
        Section("Ledger") {
            Picker("Ledger", selection: $ledgerIdentifier) {
                Text("Select a Ledger").tag(nil as LedgerIdentifier?)
                ForEach(availableLedgers) { ledger in
                    Text(verbatim: ledger.name).tag(Optional(ledger.id))
                }
            }
            .accessibilityIdentifier("SharedItemBook")
        }
    }
}
