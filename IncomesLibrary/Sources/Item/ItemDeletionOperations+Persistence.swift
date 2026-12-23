import SwiftData

public extension ItemDeletionOperations {
    /// Deletes one entry and saves the remaining balances before returning.
    ///
    /// Requires a clean calling context. Mutation and save run without suspension;
    /// failures roll back this operation and preserve the original autosave setting.
    /// Follow-ups must wait for a successful return.
    static func deleteAndSaveWithOutcome(
        context: ModelContext,
        item: Item
    ) throws -> MutationOutcome {
        try deleteAndSaveWithOutcome(context: context, items: [item])
    }

    /// Deletes a batch and saves its tag cleanup and balances in one clean context.
    ///
    /// A single-item review can only authorize deletion of that unchanged record.
    /// Pending unrelated edits are neither saved nor rolled back.
    static func deleteAndSaveWithOutcome(
        context: ModelContext,
        items: [Item],
        reviewedItem: ItemEditScopeReview? = nil
    ) throws -> MutationOutcome {
        try ItemMutationSupport.performAndSave(context: context) {
            if let reviewedItem {
                guard items.count == 1, let item = items.first else {
                    throw ItemMutationError.targetsChanged
                }
                try reviewedItem.validate(context: context, item: item, scope: .thisItem)
            }
            return try deleteWithOutcome(context: context, items: items)
        }
    }
}
