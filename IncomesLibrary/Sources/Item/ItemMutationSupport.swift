import Foundation
import SwiftData

enum ItemMutationSupport {
    static let followUpHints: Set<MutationOutcome.FollowUpHint> = [
        .refreshNotificationSchedule,
        .reloadWidgets,
        .refreshWatchSnapshot
    ]

    static func performAndSave<Value>(
        context: ModelContext,
        pendingChangesError: any Error = ItemMutationError.pendingChanges,
        operation: () throws -> Value
    ) throws -> Value {
        try MutationPersistenceSupport.withWriteAccess(context: context) {
            guard !context.hasChanges else {
                throw pendingChangesError
            }
            guard context.container.configurations.allSatisfy(\.allowsSave) else {
                throw CocoaError(.fileWriteNoPermission)
            }
            return try MutationPersistenceSupport.commit(context: context, operation: operation)
        }
    }

    static func performAndSaveCreatedItems<Value>(
        context: ModelContext,
        pendingChangesError: any Error = ItemMutationError.pendingChanges,
        operation: () throws -> MutationResult<Value>
    ) throws -> MutationResult<Value> {
        let (mutation, createdItems) = try performAndSave(
            context: context,
            pendingChangesError: pendingChangesError
        ) {
            let mutation = try operation()
            let createdItems = context.insertedModelsArray.compactMap { model in
                model as? Item
            }
            return (mutation, createdItems)
        }
        return .init(
            value: mutation.value,
            outcome: .init(
                changedIDs: .init(
                    created: Set(createdItems.map(\.persistentModelID)),
                    updated: mutation.outcome.changedIDs.updated,
                    deleted: mutation.outcome.changedIDs.deleted
                ),
                affectedDateRange: mutation.outcome.affectedDateRange,
                followUpHints: mutation.outcome.followUpHints
            )
        )
    }

    static func dateRange(from dates: [Date]) -> ClosedRange<Date>? {
        guard let minDate = dates.min(),
              let maxDate = dates.max() else {
            return nil
        }
        return minDate...maxDate
    }

    static func itemsForMutationScope(
        context: ModelContext,
        item: Item,
        scope: ItemMutationScope
    ) throws -> [Item] {
        switch scope {
        case .thisItem:
            return [item]
        case .futureItems:
            return try context.fetch(
                .items(
                    .repeatIDAndDateIsAfter(
                        repeatID: item.repeatID,
                        date: item.localDate
                    ),
                    ledgerIdentifier: item.ledgerIdentifier
                )
            )
        case .allItems:
            return try context.fetch(
                .items(.repeatIDIs(item.repeatID), ledgerIdentifier: item.ledgerIdentifier)
            )
        }
    }

    static func removeUnusedTags(
        _ candidates: [Tag],
        afterChanging changedIDs: Set<PersistentIdentifier>,
        context: ModelContext
    ) throws {
        // Cached inverse relationships may omit entries saved by another writer.
        // The fresh reader still sees our pre-save links, so exclude just the items being changed.
        let reader = ModelContext(context.container)
        let unique = Dictionary(grouping: candidates, by: \.id).compactMap(\.value.first)
        for tag in unique where TagQueryOperations.isOrphan(tag: tag) {
            if let stored = try TagQueryOperations.getByPersistentID(context: reader, persistentID: tag.id),
               TagQueryOperations.referencingItems(for: stored).contains(where: { !changedIDs.contains($0.id) }) {
                continue
            }
            TagMutationOperations.delete(tag: tag)
        }
    }

    static func cleanupCandidateTags(from items: [Item]) -> [Tag] {
        items.flatMap { item in
            (item.tags ?? []).filter { tag in
                switch tag.type {
                case .year, .yearMonth, .content, .category:
                    return true
                case .debug, .ledger, .defaultLedger, .none:
                    return false
                }
            }
        }
    }
}
