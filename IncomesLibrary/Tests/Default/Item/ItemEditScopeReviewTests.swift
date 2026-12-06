import Foundation
import SwiftData
import Testing

@testable import IncomesLibrary

@MainActor
struct ItemEditScopeReviewTests {
    @Test
    func detachedMayIsMissingFromTheReviewedAndSavedScope() throws {
        let context = testContext
        let base = shiftedDate("2026-01-01T12:00:00Z")
        _ = try createItem(context: context, input: input(base), repeatCount: 12)
        try context.save()
        let items = try context.fetch(.items(.all, order: .forward))
        let february = items[1]
        let may = items[4]
        let old = try ItemEditScopeReview(context: context, item: february, scope: .futureItems)
        _ = try ItemUpdateOperations.updateAndSaveWithOutcome(
            context: context, item: may, input: input(may.localDate, amount: 20), scope: .thisItem
        )
        #expect(throws: ItemMutationError.targetsChanged) {
            try ItemUpdateOperations.updateAndSaveWithOutcome(
                context: context,
                item: february,
                input: input(february.localDate, amount: 30),
                scope: .futureItems,
                reviewedScope: old
            )
        }
        let review = try ItemEditScopeReview(context: context, item: february, scope: .futureItems)
        #expect(review.records.count == 10)
        let expected: [ItemEditMonthCoverage] = [
            .months(items[1].utcDate...items[3].utcDate),
            .months(items[5].utcDate...items[11].utcDate)
        ]
        #expect(review.coverage == expected)
        let outcome = try ItemUpdateOperations.updateAndSaveWithOutcome(
            context: context,
            item: february,
            input: input(february.localDate, amount: 30),
            scope: .futureItems,
            reviewedScope: review
        )
        #expect(outcome.changedIDs.updated == Set(review.records.map(\.itemID)))
        #expect(may.outgo == 20 && items[0].outgo == 10)
    }

    @Test
    func shiftingAMonthEndSeriesShowsBothMarchOccurrences() throws {
        let context = testContext
        _ = try createItem(context: context, input: input(shiftedDate("2026-01-30T12:00:00Z")), repeatCount: 3)
        try context.save()
        let items = try context.fetch(.items(.all, order: .forward))
        _ = try ItemUpdateOperations.updateAndSaveWithOutcome(
            context: context, item: items[0], input: input(shiftedDate("2026-01-31T12:00:00Z")), scope: .allItems
        )
        let review = try ItemEditScopeReview(context: context, item: items[0], scope: .allItems)
        let march = Array(review.records.suffix(2))
        #expect(march.map(\.utcDate) == [isoDate("2026-03-01T00:00:00Z"), isoDate("2026-03-31T00:00:00Z")])
        #expect(review.coverage.last == .occurrences(march))
        let lastOnly = try ItemEditScopeReview(context: context, item: items[2], scope: .futureItems)
        #expect(lastOnly.coverage == [.occurrences([march[1]])])
    }

    @Test
    func removingTheSelectedOccurrenceInvalidatesItsSingleItemReview() throws {
        let context = testContext
        let draft = input(shiftedDate("2026-02-14T12:00:00Z"))
        let item = try createItem(context: context, input: draft, repeatCount: 2)
        try context.save()
        let review = try ItemEditScopeReview(context: context, item: item, scope: .thisItem)
        _ = try ItemDeletionOperations.deleteAndSaveWithOutcome(context: context, item: item)
        #expect(throws: ItemMutationError.targetsChanged) {
            try ItemUpdateOperations.updateAndSaveWithOutcome(
                context: context,
                item: item,
                input: draft,
                scope: .thisItem,
                reviewedScope: review
            )
        }
        #expect(try context.fetchCount(.items(.all)) == 1)
    }

    private func input(_ date: Date, amount: Decimal = 10) -> ItemFormInput {
        .init(date: date, content: "Rent", income: 0, outgo: amount, category: "Housing")
    }
}
