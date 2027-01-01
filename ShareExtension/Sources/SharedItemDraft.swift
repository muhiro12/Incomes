import Foundation
import IncomesLibrary

/// Presentation-only fields; validation and persistence remain with canonical Item Operations.
struct SharedItemDraft {
    var ledgerIdentifier: LedgerIdentifier?
    var date = Date.now
    var content = ""
    var incomeText = ""
    var outgoText = ""
    var category = ""
    var priorityText = "0"
    var hasUnspecifiedDate = false
    var hasUnspecifiedAmount = false

    var input: ItemFormInput? {
        guard let ledgerIdentifier else {
            return nil
        }
        return .init(
            date: date,
            content: content,
            incomeText: incomeText,
            outgoText: outgoText,
            category: category,
            priorityText: priorityText,
            ledgerIdentifier: ledgerIdentifier
        )
    }

    mutating func apply(_ update: ItemFormInferenceUpdate) {
        date = update.date ?? date
        content = update.content
        incomeText = update.incomeText
        outgoText = update.outgoText
        category = update.category
        hasUnspecifiedDate = update.hasUnspecifiedDate
        hasUnspecifiedAmount = update.hasUnspecifiedAmount
    }
}
