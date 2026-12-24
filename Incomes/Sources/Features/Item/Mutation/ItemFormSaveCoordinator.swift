//
//  ItemFormSaveCoordinator.swift
//  Incomes
//
//  Created by Codex on 2025/09/08.
//

import MHPlatform
import SwiftData

enum ItemFormSaveCoordinator {
    struct Request {
        let mode: ItemFormSaveMode
        let item: Item?
        let formInputData: ItemFormInput
        let repeatMonthSelections: Set<RepeatMonthSelection>
        let review: ItemBalanceProjectionReview?
    }

    @MainActor
    static func save(
        context: ModelContext,
        request: Request,
        dependencies: ItemMutationWorkflowDependencies
    ) async throws -> ItemFormSaveOutcome {
        switch request.mode {
        case .create:
            _ = try await ItemCreateCoordinator.create(
                context: context,
                input: request.formInputData,
                repeatMonthSelections: request.repeatMonthSelections,
                dependencies: dependencies,
                review: request.review
            )
            return .didSave
        case .edit:
            return try await saveEdit(
                context: context,
                request: request,
                dependencies: dependencies
            )
        }
    }

    @MainActor
    @discardableResult
    static func save(
        scope: ItemMutationScope,
        context: ModelContext,
        item: Item,
        formInputData: ItemFormInput,
        dependencies: ItemMutationWorkflowDependencies,
        review: ItemBalanceProjectionReview? = nil,
        reviewedScope: ItemEditScopeReview? = nil
    ) async throws -> ItemEntity? {
        let metadata = IncomesLogging.metadata(
            ("mode", "edit"),
            ("scope", scope.logValue),
            ("item_id_present", "true"),
            ("reviewed", review != nil ? "true" : "false"),
            ("category_present", IncomesLogging.presence(formInputData.category)),
            ("content_present", IncomesLogging.presence(formInputData.content))
        )
        dependencies.logger.notice(
            "item_save.requested",
            metadata: metadata
        )

        do {
            try await IncomesMutationWorkflow.checkUpdateRequirement()
            let saved: ItemEntity? = try await MHMutationWorkflow.runThrowing(
                name: mutationName(for: scope),
                operation: {
                    let outcome = try updateOutcome(
                        context: context,
                        item: item,
                        formInputData: formInputData,
                        scope: scope,
                        reviews: (review, reviewedScope)
                    )
                    // Capture the intent result before asynchronous follow-ups can yield to another edit.
                    return (outcome.followUpHints, reviewedScope == nil ? nil : ItemEntity(item))
                },
                adapter: ItemMutationAdapterFactory.makeForSave(
                    notificationService: dependencies.notificationService,
                    reviewLogger: dependencies.reviewLogger
                ),
                projection: .closures(
                    afterSuccess: { $0.0 },
                    returning: { $0.1 }
                ),
                onEvent: MHMutationWorkflowLogger(logger: dependencies.logger).onEvent()
            )
            dependencies.logger.notice("item_save.completed", metadata: metadata)
            return saved
        } catch {
            dependencies.logger.error(
                "item_save.failed",
                metadata: IncomesLogging.errorMetadata(error, context: metadata)
            )
            throw error
        }
    }

    @MainActor
    private static func saveEdit(
        context: ModelContext,
        request: Request,
        dependencies: ItemMutationWorkflowDependencies
    ) async throws -> ItemFormSaveOutcome {
        guard let item = request.item else {
            dependencies.logger.error(
                "item_save.failed",
                metadata: IncomesLogging.metadata(
                    ("mode", "edit"),
                    ("failure_reason", "missing_item")
                )
            )
            throw ItemError.itemNotFound
        }
        if request.review == nil,
           try ItemUpdateOperations.requiresScopeSelection(
            context: context,
            item: item
           ) {
            dependencies.logger.notice(
                "item_save.scope_selection_required",
                metadata: IncomesLogging.metadata(
                    ("mode", "edit"),
                    ("item_id_present", "true")
                )
            )
            return .requiresScopeSelection
        }
        try await save(
            scope: request.review?.scope ?? .thisItem,
            context: context,
            item: item,
            formInputData: request.formInputData,
            dependencies: dependencies,
            review: request.review
        )
        return .didSave
    }

    /// Revalidates a reviewed projection and applies the update without suspending in between.
    @MainActor
    private static func updateOutcome(
        context: ModelContext,
        item: Item,
        formInputData: ItemFormInput,
        scope: ItemMutationScope,
        reviews: (balance: ItemBalanceProjectionReview?, scope: ItemEditScopeReview?)
    ) throws -> MutationOutcome {
        try LedgerMutationAccess.requireEditing([formInputData.ledgerIdentifier])
        guard let review = reviews.balance else {
            return try ItemUpdateOperations.updateAndSaveWithOutcome(
                context: context,
                item: item,
                input: formInputData,
                scope: scope,
                reviewedScope: reviews.scope
            )
        }
        return try ItemUpdateOperations.updateAndSaveWithOutcome(
            context: context,
            item: item,
            input: formInputData,
            review: review
        )
    }

    private static func mutationName(
        for scope: ItemMutationScope
    ) -> String {
        switch scope {
        case .thisItem:
            ItemMutationWorkflowName.updateThisItem
        case .futureItems:
            ItemMutationWorkflowName.updateFutureItems
        case .allItems:
            ItemMutationWorkflowName.updateAllItems
        }
    }
}

private extension ItemMutationScope {
    var logValue: String {
        switch self {
        case .thisItem:
            "this_item"
        case .futureItems:
            "future_items"
        case .allItems:
            "all_items"
        }
    }
}
