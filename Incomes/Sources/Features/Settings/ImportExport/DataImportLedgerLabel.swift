import SwiftUI

/// Identifies the affected book even when names and financial values match.
struct DataImportLedgerLabel: View {
    @Environment(\.importLedgerNames)
    private var names

    let identifier: LedgerIdentifier

    private var title: String {
        let fallback =
            identifier == .default
            ? String(localized: "Default Ledger") : String(localized: "Unavailable Ledger")
        let name = names[identifier] ?? fallback
        return LedgerSelectionTitle.title(identifier: identifier, name: name, names: names)
    }

    var body: some View {
        Text(verbatim: title).font(.caption).foregroundStyle(.secondary).textCase(nil)
    }
}

extension ItemImportDifference {
    var ledgerNameMatchNotice: String? {
        guard !ledgersMatchedByName.isEmpty else {
            return nil
        }
        let names = ledgersMatchedByName.map(\.name).formatted(.list(type: .and))
        return String(localized: """
            Existing ledgers matched by name: \(names). Replace can remove items from these ledgers.
            """)
    }
}
