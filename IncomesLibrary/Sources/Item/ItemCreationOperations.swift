import Foundation
import SwiftData

/// Domain operations for creating `Item` models.
public enum ItemCreationOperations {
    /// The minimum repeat count accepted by user-facing creation inputs.
    public static let minimumRepeatCount = ItemRepeatCountLimits.minimum
    /// The maximum repeat count accepted by user-facing creation inputs.
    public static let maximumRepeatCount = ItemRepeatCountLimits.maximum
    /// The default repeat count for user-facing creation inputs.
    public static let defaultRepeatCount = ItemRepeatCountLimits.defaultValue
    /// The selectable repeat count range for user-facing creation inputs.
    public static let repeatCountRange = ItemRepeatCountLimits.range

    /// Creates an item and optional repeating items, and returns mutation metadata.
    public static func createWithOutcome(
        context: ModelContext,
        input: ItemFormInput,
        repeatMonthSelections: Set<RepeatMonthSelection>
    ) throws -> MutationResult<Item> {
        try input.validate()
        try LedgerOperations.requireAvailable(input.ledgerIdentifier, context: context)
        let calendar = Calendar.current
        let offsets = RepeatMonthSelectionRules.additionalMonthOffsets(
            repeatMonthSelections,
            baseDate: input.date,
            calendar: calendar
        )
        return try createWithOutcome(
            context: context,
            values: ItemStoredValues(formInput: input),
            monthOffsets: offsets,
            calendar: calendar
        )
    }

    /// Creates item(s) for an explicitly reviewed projection after revalidating it.
    ///
    /// Validation and creation run without suspension in the calling context.
    public static func createWithOutcome(
        context: ModelContext,
        input: ItemFormInput,
        repeatMonthSelections: Set<RepeatMonthSelection>,
        review: ItemBalanceProjectionReview
    ) throws -> MutationResult<Item> {
        try ItemBalanceProjectionOperations.validateCreateReview(
            context: context,
            review: review,
            input: input,
            repeatMonthSelections: repeatMonthSelections
        )
        return try createWithOutcome(
            context: context,
            input: input,
            repeatMonthSelections: repeatMonthSelections
        )
    }

    /// Creates an item with monthly repeat count, and returns mutation metadata.
    public static func createWithOutcome(
        context: ModelContext,
        input: ItemFormInput,
        repeatCount: Int
    ) throws -> MutationResult<Item> {
        try input.validate()
        try LedgerOperations.requireAvailable(input.ledgerIdentifier, context: context)
        return try createWithOutcome(
            context: context,
            values: ItemStoredValues(formInput: input),
            monthOffsets: (0..<repeatCount).dropFirst(),
            calendar: .current
        )
    }

    /// Creates an item and optional repeating items, then recalculates balances.
    public static func create(
        context: ModelContext,
        input: ItemFormInput,
        repeatMonthSelections: Set<RepeatMonthSelection>
    ) throws -> Item {
        try createWithOutcome(
            context: context,
            input: input,
            repeatMonthSelections: repeatMonthSelections
        ).value
    }

    /// Creates an item using shared form input and simple monthly repetition count.
    public static func create(
        context: ModelContext,
        input: ItemFormInput,
        repeatCount: Int
    ) throws -> Item {
        try createWithOutcome(
            context: context,
            input: input,
            repeatCount: repeatCount
        ).value
    }
}

private extension ItemCreationOperations {
    static func createWithOutcome(
        context: ModelContext,
        values: ItemStoredValues,
        monthOffsets: some Sequence<Int>,
        calendar: Calendar
    ) throws -> MutationResult<Item> {
        let repeatID = UUID()
        let item = try Item.create(context: context, values: values, repeatID: repeatID)
        var items = [item]
        for offset in monthOffsets {
            guard let date = calendar.date(byAdding: .month, value: offset, to: values.date) else {
                assertionFailure()
                continue
            }
            let repeatItem = try Item.create(
                context: context,
                values: values.replacing(date: date),
                repeatID: repeatID
            )
            items.append(repeatItem)
        }
        items.forEach(context.insert)
        try BalanceCalculator.calculate(in: context, for: items)

        let createdItems = try context.fetch(
            .items(.repeatIDIs(item.repeatID), ledgerIdentifier: item.ledgerIdentifier)
        )
        let createdIDs = Set(createdItems.map(\.persistentModelID))
        return .init(
            value: item,
            outcome: .init(
                changedIDs: .init(created: createdIDs),
                affectedDateRange: ItemMutationSupport.dateRange(
                    from: createdItems.map(\.localDate)
                ),
                followUpHints: ItemMutationSupport.followUpHints
            )
        )
    }
}
