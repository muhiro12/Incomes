import Foundation
import SwiftData
import Testing

@testable import IncomesLibrary

@MainActor
struct SingleItemMutationTests {
    @Test
    func amountCorrectionPreservesLegacyCategoryAndPriority() throws {
        let context = testContext
        let target = try Item.create(
            context: context,
            values: .init(date: .now, content: "Bill", income: 0, outgo: 1, category: "Others", priority: -1),
            repeatID: UUID()
        )
        try context.save()
        let input = ItemFormInput(
            editing: target, date: nil, content: nil, income: nil, outgo: 2, category: nil, priority: nil
        )
        _ = try ItemUpdateOperations.updateAndSaveWithOutcome(
            context: context, item: target, input: input, scope: .thisItem
        )
        #expect(target.category?.name == "Others")
        #expect(target.priority == -1 && target.outgo == 2)
    }

    @Test(arguments: [false, true])
    func sharedTagsSurviveSingleEditAndDeletion(editFirst: Bool) throws {
        let context = testContext
        let owner = try LedgerOperations.create(context: context, name: "Other").id
        let target = try insert(in: context, owner: owner)
        let survivor = try insert(in: context, owner: .default)
        try context.save()
        let original = ItemBalanceProjectionReview.RecordSignature(survivor)
        let shared = Set((survivor.tags ?? []).filter { $0.type?.isLedgerOwnership != true }.map(\.id))
        #expect(shared.count == 4)
        #expect(shared.isSubset(of: Set((target.tags ?? []).map(\.id))))
        let before = try ItemEditScopeReview(context: context, item: target, scope: .thisItem)
        if editFirst {
            _ = try ItemUpdateOperations.updateAndSaveWithOutcome(
                context: context, item: target, input: changedInput(target), scope: .thisItem, reviewedScope: before
            )
            #expect(throws: ItemMutationError.targetsChanged) {
                try ItemDeletionOperations.deleteAndSaveWithOutcome(
                    context: context, items: [target], reviewedItem: before
                )
            }
        }
        let review = try ItemEditScopeReview(context: context, item: target, scope: .thisItem)
        _ = try ItemDeletionOperations.deleteAndSaveWithOutcome(context: context, items: [target], reviewedItem: review)
        let reader = ModelContext(context.container)
        let remaining = try reader.fetch(.allLedgerItems())
        #expect(remaining.map(ItemBalanceProjectionReview.RecordSignature.init) == [original])
        let tags = try reader.fetch(FetchDescriptor<IncomesLibrary.Tag>())
        #expect(Set(tags.filter { $0.type?.isLedgerOwnership != true }.map(\.id)) == shared)
        for tag in tags where shared.contains(tag.id) {
            #expect(tag.items?.map(\.id) == [original.itemID])
        }
        try LedgerOperations.requireAvailable(owner, context: reader)
    }

    @Test(arguments: [false, true])
    func tagSharedByAnotherWriterDuringReviewStaysAttached(edit: Bool) throws {
        let context = testContext
        let owner = try LedgerOperations.create(context: context, name: "Other").id
        let target = try insert(in: context, owner: .default)
        try context.save()
        let before = try ItemEditScopeReview(context: context, item: target, scope: .thisItem)
        let tags = ItemMutationSupport.cleanupCandidateTags(from: [target])
        let tagIDs = Set(tags.map(\.id))
        #expect(tags.allSatisfy { tag in tag.items?.count == 1 })
        let writer = ModelContext(context.container)
        let added = try insert(in: writer, owner: owner)
        try writer.save()
        if edit {
            _ = try ItemUpdateOperations.updateAndSaveWithOutcome(
                context: context, item: target, input: changedInput(target), scope: .thisItem, reviewedScope: before
            )
        } else {
            _ = try ItemDeletionOperations.deleteAndSaveWithOutcome(
                context: context, items: [target], reviewedItem: before
            )
        }
        let reader = ModelContext(context.container)
        let survivor = try #require(try ItemQueryOperations.item(context: reader, persistentID: added.id))
        let references = ItemMutationSupport.cleanupCandidateTags(from: [survivor])
        #expect(Set(references.map(\.id)) == tagIDs)
        #expect(survivor.category?.name == "Food")
        #expect(survivor.ledgerIdentifier == owner)
    }

    @Test
    func singleReviewRejectsAnotherRecordBatchAndConcurrentChange() throws {
        let context = testContext
        let target = try insert(in: context, owner: .default)
        let other = try insert(in: context, owner: .default)
        try context.save()
        let before = try ItemEditScopeReview(context: context, item: target, scope: .thisItem)
        for items in [[other], [target, other]] {
            #expect(throws: ItemMutationError.targetsChanged) {
                try ItemDeletionOperations.deleteAndSaveWithOutcome(
                    context: context, items: items, reviewedItem: before
                )
            }
        }
        let writer = ModelContext(context.container)
        let stored = try #require(try ItemQueryOperations.item(context: writer, persistentID: target.id))
        _ = try ItemUpdateOperations.updateAndSaveWithOutcome(
            context: writer, item: stored, input: changedInput(stored), scope: .thisItem
        )
        #expect(throws: ItemMutationError.targetsChanged) {
            try ItemDeletionOperations.deleteAndSaveWithOutcome(context: context, items: [target], reviewedItem: before)
        }
        #expect(throws: ItemMutationError.targetsChanged) {
            try ItemUpdateOperations.updateAndSaveWithOutcome(
                context: context, item: target, input: changedInput(target), scope: .thisItem, reviewedScope: before
            )
        }
        let reader = ModelContext(context.container)
        #expect(try reader.fetch(.allLedgerItems()).map(\.content).sorted() == ["Changed", "Shared"])
    }

    private func insert(in context: ModelContext, owner: LedgerIdentifier) throws -> Item {
        try Item.create(
            context: context,
            values: .init(
                date: .now,
                content: "Shared",
                income: 1,
                outgo: 0,
                category: "Food",
                priority: 0,
                ledgerIdentifier: owner
            ),
            repeatID: UUID()
        )
    }

    private func changedInput(_ item: Item) -> ItemFormInput {
        .init(
            date: item.localDate,
            content: "Changed",
            income: 2,
            outgo: 0,
            category: "Travel",
            ledgerIdentifier: item.ledgerIdentifier
        )
    }
}
