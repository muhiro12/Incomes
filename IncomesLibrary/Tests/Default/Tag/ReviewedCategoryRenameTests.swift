import Foundation
@testable import IncomesLibrary
import SwiftData
import Testing

@MainActor
struct ReviewedCategoryRenameTests {
    private let testIncome: Decimal = 25
    private let testOutgo: Decimal = 10
    private let testPriority = 4
    private let testBalance: Decimal = 123

    @Test
    func mergesIndependentItemsAndRepeatSeriesWithoutChangingFinancialRecords() throws {
        let context = ModelContext(try ModelContainerFactory.inMemory())
        let other = try LedgerOperations.create(context: context, name: "Other").id
        let repeatID = UUID()
        let first = try item(context: context, content: "First", category: "Food", repeatID: repeatID)
        let second = try item(context: context, content: "Second", category: "Food", repeatID: repeatID)
        let independent = try item(context: context, content: "Independent", category: "Food")
        let destination = try item(context: context, content: "Destination", category: "Travel")
        let otherSource = try item(context: context, content: "Other source", category: "Food", owner: other)
        let otherDestination = try item(
            context: context, content: "Other destination", category: "Travel", owner: other
        )
        let unrelated = try item(context: context, content: "Unrelated", category: "Other category")
        let all = [first, second, independent, destination, otherSource, otherDestination, unrelated]
        try context.save()

        let sourceTag = try #require(first.category)
        let destinationTag = try #require(destination.category)
        let snapshot = all.map(FinancialRecord.init)
        let preview = try TagRenameOperations.previewReviewedCategoryRename(
            context: context, tag: sourceTag, to: " Travel "
        )
        #expect(preview.canApply)
        #expect(preview.isMerge)
        #expect(preview.affectedItemCount == 3)
        #expect(preview.destinationItemCount == 1)
        #expect(all.map(FinancialRecord.init) == snapshot)
        #expect(!context.hasChanges)

        let renamed = try TagRenameOperations.renameReviewedCategoryAndSave(context: context, preview: preview)

        #expect(renamed.id == destinationTag.id)
        #expect([first, second, independent, destination].allSatisfy { $0.category?.id == destinationTag.id })
        #expect(otherSource.category?.id == sourceTag.id)
        #expect(otherDestination.category?.id == destinationTag.id)
        #expect(unrelated.category?.name == "Other category")
        #expect(all.map(FinancialRecord.init) == snapshot)
        #expect(TagQueryOperations.items(for: sourceTag, ledgerIdentifier: .default).isEmpty)
        #expect(TagQueryOperations.items(for: sourceTag, ledgerIdentifier: other).count == 1)
        #expect(TagQueryOperations.items(for: renamed, ledgerIdentifier: .default).count == 4)
        #expect(!context.hasChanges)
    }

    @Test
    func removesOnlyUnusedSourcesAndTreatsOtherLedgerDestinationAsRename() throws {
        let context = ModelContext(try ModelContainerFactory.inMemory())
        let other = try LedgerOperations.create(context: context, name: "Other").id
        let source = try item(context: context, content: "Source", category: "Food")
        let otherDestination = try item(
            context: context, content: "Other destination", category: "Travel", owner: other
        )
        try context.save()
        let tag = try #require(source.category)
        let otherTag = try #require(otherDestination.category)
        let preview = try TagRenameOperations.previewReviewedCategoryRename(
            context: context, tag: tag, to: "Travel"
        )

        #expect(preview.canApply)
        #expect(!preview.isMerge)
        #expect(preview.destinationItemCount == 0)

        let renamed = try TagRenameOperations.renameReviewedCategoryAndSave(context: context, preview: preview)
        #expect(renamed.id == otherTag.id)
        #expect(source.category?.id == renamed.id)
        #expect(otherDestination.category?.id == otherTag.id)
        #expect(try TagQueryOperations.getByName(context: context, name: "Food", type: .category) == nil)
    }

    @Test
    func rejectsAChangedSourceOrDestinationMembershipEvenAtTheSameCount() throws {
        let context = ModelContext(try ModelContainerFactory.inMemory())
        let source = try item(context: context, content: "Source", category: "Food")
        let destination = try item(context: context, content: "Destination", category: "Travel")
        let replacement = try item(context: context, content: "Replacement", category: "Other")
        try context.save()
        let sourceTag = try #require(source.category)
        let destinationTag = try #require(destination.category)
        let replacementTag = try #require(replacement.category)
        let preview = try TagRenameOperations.previewReviewedCategoryRename(
            context: context, tag: sourceTag, to: "Travel"
        )

        destination.modify(tags: (destination.tags ?? []).filter { $0.type != .category } + [replacementTag])
        replacement.modify(tags: (replacement.tags ?? []).filter { $0.type != .category } + [destinationTag])
        try context.save()
        #expect(throws: ItemMutationError.targetsChanged) {
            try TagRenameOperations.renameReviewedCategoryAndSave(context: context, preview: preview)
        }
        #expect(source.category?.id == sourceTag.id)
        #expect(replacement.category?.id == destinationTag.id)
        #expect(destination.category?.id == replacementTag.id)
        #expect(!context.hasChanges)

        let refreshed = try TagRenameOperations.previewReviewedCategoryRename(
            context: context, tag: sourceTag, to: "Travel"
        )
        source.modify(tags: (source.tags ?? []).filter { $0.type != .category } + [replacementTag])
        destination.modify(tags: (destination.tags ?? []).filter { $0.type != .category } + [sourceTag])
        try context.save()
        #expect(throws: ItemMutationError.targetsChanged) {
            try TagRenameOperations.renameReviewedCategoryAndSave(context: context, preview: refreshed)
        }
        #expect(destination.category?.id == sourceTag.id)
        #expect(source.category?.id == replacementTag.id)
        #expect(!context.hasChanges)
    }

    @Test
    func rejectsMembershipCommittedByAnotherContextAfterReview() throws {
        try SaveFailureFixture.withStore { fixture in
            let context = fixture.context
            let source = try item(context: context, content: "Source", category: "Food")
            _ = try item(context: context, content: "Destination", category: "Travel")
            try context.save()
            let tag = try #require(source.category)
            let preview = try TagRenameOperations.previewReviewedCategoryRename(
                context: context, tag: tag, to: "Travel"
            )
            let writer = try fixture.reopenedContext()
            _ = try item(context: writer, content: "New member", category: "Food")
            try writer.save()

            #expect(throws: ItemMutationError.targetsChanged) {
                try TagRenameOperations.renameReviewedCategoryAndSave(context: context, preview: preview)
            }
            let reader = try fixture.reopenedContext()
            let original = try category(named: "Food", context: reader)
            #expect(TagQueryOperations.items(for: original, ledgerIdentifier: .default).count == 2)
            let destination = try category(named: "Travel", context: reader)
            #expect(TagQueryOperations.items(for: destination, ledgerIdentifier: .default).count == 1)
        }
    }

    @Test
    func protectsReservedNamesAndKeepsUnreviewedRenameContract() throws {
        let context = ModelContext(try ModelContainerFactory.inMemory())
        let source = try item(context: context, content: "Source", category: "Food")
        _ = try item(context: context, content: "Destination", category: "Travel")
        try context.save()
        let tag = try #require(source.category)
        for name in ["  Food  ", "Others", ""] {
            let preview = try TagRenameOperations.previewReviewedCategoryRename(context: context, tag: tag, to: name)
            #expect(!preview.canApply)
            #expect(!preview.isMerge)
        }
        #expect(throws: TagRenameError.duplicateTargetName) {
            try TagRenameOperations.renameCategoryAndSave(context: context, tag: tag, to: "Travel")
        }
        #expect(tag.name == "Food")
    }

    @Test
    func rejectsReadOnlyMergeBeforeMutatingAndCanRetryAgainstTheWritableStore() throws {
        try SaveFailureFixture.withStore { fixture in
            _ = try item(context: fixture.context, content: "Source", category: "Food")
            _ = try item(context: fixture.context, content: "Destination", category: "Travel")
            try fixture.context.save()
            let context = try fixture.readOnlyContext()
            let tag = try category(named: "Food", context: context)
            let preview = try TagRenameOperations.previewReviewedCategoryRename(
                context: context, tag: tag, to: "Travel"
            )
            #expect(preview.isMerge)
            #expect(throws: CocoaError.self) {
                try TagRenameOperations.renameReviewedCategoryAndSave(context: context, preview: preview)
            }
            #expect(tag.name == "Food")
            #expect(!context.hasChanges)
            let retry = try fixture.reopenedContext()
            let savedSource = try category(named: "Food", context: retry)
            let refreshed = try TagRenameOperations.previewReviewedCategoryRename(
                context: retry, tag: savedSource, to: "Travel"
            )
            let renamed = try TagRenameOperations.renameReviewedCategoryAndSave(context: retry, preview: refreshed)
            #expect(TagQueryOperations.items(for: renamed, ledgerIdentifier: .default).count == 2)
            let reader = try fixture.reopenedContext()
            #expect(try TagQueryOperations.getByName(context: reader, name: "Food", type: .category) == nil)
            let savedDestination = try category(named: "Travel", context: reader)
            #expect(TagQueryOperations.items(for: savedDestination, ledgerIdentifier: .default).count == 2)
        }
    }

    @Test
    func rejectsPendingChangesWithoutRollingThemBack() throws {
        let context = ModelContext(try ModelContainerFactory.inMemory())
        let source = try item(context: context, content: "Source", category: "Food")
        _ = try item(context: context, content: "Destination", category: "Travel")
        try context.save()
        let tag = try #require(source.category)
        let preview = try TagRenameOperations.previewReviewedCategoryRename(context: context, tag: tag, to: "Travel")
        let unsaved = try item(context: context, content: "Unsaved", category: "Food")
        #expect(throws: TagRenameError.pendingChanges) {
            try TagRenameOperations.renameReviewedCategoryAndSave(context: context, preview: preview)
        }
        #expect(context.hasChanges)
        #expect(unsaved.category?.id == tag.id)
        #expect(source.category?.id == tag.id)
    }
}

private extension ReviewedCategoryRenameTests {
    struct FinancialRecord: Equatable {
        let id: PersistentIdentifier
        let content: String
        let date: Date
        let income: Decimal
        let outgo: Decimal
        let repeatID: UUID
        let priority: Int
        let balance: Decimal
        let ledger: LedgerIdentifier
        let otherTagIDs: Set<PersistentIdentifier>

        init(_ item: Item) {
            id = item.persistentModelID
            content = item.content
            date = item.utcDate
            income = item.income
            outgo = item.outgo
            repeatID = item.repeatID
            priority = item.priority
            balance = item.balance
            ledger = item.ledgerIdentifier
            otherTagIDs = Set((item.tags ?? []).filter { $0.type != .category }.map(\.persistentModelID))
        }
    }

    func category(named name: String, context: ModelContext) throws -> IncomesLibrary.Tag {
        try #require(try TagQueryOperations.getByName(context: context, name: name, type: .category))
    }

    func item(
        context: ModelContext,
        content: String,
        category: String,
        owner: LedgerIdentifier = .default,
        repeatID: UUID = UUID()
    ) throws -> Item {
        let item = try Item.create(
            context: context,
            values: .init(
                date: .now,
                content: content,
                income: testIncome,
                outgo: testOutgo,
                category: category,
                priority: testPriority,
                ledgerIdentifier: owner
            ),
            repeatID: repeatID
        )
        item.modify(balance: testBalance)
        return item
    }
}
