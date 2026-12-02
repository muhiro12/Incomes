import SwiftUI

/// One file or store item shown for review.
struct DataImportItemRow: View {
    let item: IncomesFileItem
    let currencyCode: String?
    var source: LocalizedStringKey?
    var showsPriority = false

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            details
            Spacer()
            VStack(alignment: .trailing) {
                if item.income != .zero {
                    Text(verbatim: amountText(item.income))
                }
                if item.outgo != .zero || item.income == .zero {
                    Text(verbatim: amountText(-item.outgo))
                }
            }
            .monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }
}

private extension DataImportItemRow {
    var details: some View {
        VStack(alignment: .leading) {
            DataImportLedgerLabel(identifier: item.ledgerIdentifier)
            if let source {
                Text(source)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            if item.content.isEmpty {
                Text("No description")
                    .foregroundStyle(.secondary)
            } else {
                Text(item.content)
            }
            Text(item.localDate, format: .dateTime.year().month().day())
                .font(.caption)
                .foregroundStyle(.secondary)
            if showsPriority {
                Text("Priority: \(item.priority)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if !item.category.isEmpty {
                Text(item.category)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    func amountText(_ value: Decimal) -> String {
        let precision = 1...AmountPrecision.maximumSignificantDigits
        let amount = value.formatted(.number.precision(.significantDigits(precision)))
        guard let currencyCode = IncomesFileCurrency.displayCode(currencyCode) else {
            return amount
        }
        return "\(amount) \(currencyCode)"
    }
}
