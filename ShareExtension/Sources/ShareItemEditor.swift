import IncomesLibrary
import SwiftUI

struct ShareItemEditor: View {
    @Binding var draft: SharedItemDraft
    let source: String
    let availableLedgers: [LedgerRecord]

    var body: some View {
        Form {
            ledgerSection
            Section("Item") {
                DatePicker("Date", selection: $draft.date, displayedComponents: .date)
                TextField("Content", text: $draft.content, axis: .vertical)
                    .accessibilityIdentifier("SharedItemContent")
                TextField("Income", text: $draft.incomeText)
                    .keyboardType(.decimalPad)
                TextField("Outgo", text: $draft.outgoText)
                    .keyboardType(.decimalPad)
                TextField("Category", text: $draft.category)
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
        .onChange(of: draft.date) { draft.hasUnspecifiedDate = false }
        .onChange(of: draft.incomeText) { draft.hasUnspecifiedAmount = false }
        .onChange(of: draft.outgoText) { draft.hasUnspecifiedAmount = false }
    }

    private var ledgerSection: some View {
        Section("Ledger") {
            Picker("Ledger", selection: $draft.ledgerIdentifier) {
                Text("Select a Ledger").tag(nil as LedgerIdentifier?)
                ForEach(availableLedgers) { ledger in
                    Text(verbatim: ledger.name).tag(Optional(ledger.id))
                }
            }
            .accessibilityIdentifier("SharedItemBook")
        }
    }
}
