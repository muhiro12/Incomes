import MHPlatform
import SwiftData

enum ItemDeleteCoordinator {
    @MainActor
    static func delete(
        context: ModelContext,
        item: Item,
        notificationService: NotificationService,
        logger: MHLogger,
        reviewedItem: ItemEditScopeReview? = nil
    ) async throws {
        try await delete(
            context: context,
            items: [item],
            notificationService: notificationService,
            logger: logger,
            reviewedItem: reviewedItem
        )
    }

    @MainActor
    static func delete(
        context: ModelContext,
        items: [Item],
        notificationService: NotificationService,
        logger: MHLogger,
        reviewedItem: ItemEditScopeReview? = nil
    ) async throws {
        guard !items.isEmpty else {
            logSkippedDelete(logger: logger)
            return
        }

        let metadata = deleteMetadata(for: items)
        logger.notice(
            "item_delete.requested",
            metadata: metadata
        )

        do {
            try await runDeleteWorkflow(
                context: context,
                items: items,
                notificationService: notificationService,
                logger: logger,
                reviewedItem: reviewedItem
            )
            logger.notice(
                "item_delete.completed",
                metadata: metadata
            )
        } catch {
            logger.error(
                "item_delete.failed",
                metadata: IncomesLogging.errorMetadata(error, context: metadata)
            )
            throw error
        }
    }
}

private extension ItemDeleteCoordinator {
    static func logSkippedDelete(
        logger: MHLogger
    ) {
        logger.info(
            "item_delete.skipped",
            metadata: IncomesLogging.metadata(
                ("item_count", "0")
            )
        )
    }

    @MainActor
    static func runDeleteWorkflow(
        context: ModelContext,
        items: [Item],
        notificationService: NotificationService,
        logger: MHLogger,
        reviewedItem: ItemEditScopeReview?
    ) async throws {
        try await IncomesMutationWorkflow.checkUpdateRequirement()
        _ = try await MHMutationWorkflow.runThrowing(
            name: deleteWorkflowName(for: items),
            operation: {
                let owners = reviewedItem?.records.map(\.ledgerIdentifier) ?? items.map(\.ledgerIdentifier)
                try LedgerMutationAccess.requireEditing(Set(owners))
                return try ItemDeletionOperations.deleteAndSaveWithOutcome(
                    context: context,
                    items: items,
                    reviewedItem: reviewedItem
                )
            },
            adapter: ItemMutationAdapterFactory.makeForDelete(
                notificationService: notificationService
            ),
            projection: .closures(
                afterSuccess: { outcome in
                    outcome.followUpHints
                },
                returning: { _ in
                    ()
                }
            ),
            onEvent: MHMutationWorkflowLogger(logger: logger).onEvent()
        )
    }

    static func deleteWorkflowName(
        for items: [Item]
    ) -> String {
        items.count == 1
            ? ItemMutationWorkflowName.deleteItem
            : ItemMutationWorkflowName.deleteItems
    }

    static func deleteMetadata(
        for items: [Item]
    ) -> [String: String] {
        IncomesLogging.metadata(
            ("item_count", IncomesLogging.count(items.count))
        )
    }
}
