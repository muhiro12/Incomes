import Foundation
@testable import IncomesLibrary
import Testing

struct ItemPredicateTests {
    @Test
    func filters_by_amount_and_repeat_membership() throws {
        let context = testContext
        let date = shiftedDate("2024-07-01T00:00:00Z")
        let first = try createItem(
            context: context,
            input: .init(date: date, content: "Low", income: 0, outgo: 10, category: "Test")
        )
        _ = try createItem(
            context: context,
            input: .init(date: date, content: "Mid", income: 10, outgo: 50, category: "Test")
        )
        _ = try createItem(
            context: context,
            input: .init(date: date, content: "High", income: 5, outgo: 100, category: "Test")
        )

        #expect(try context.fetch(.items(.matchingNone)).isEmpty)
        #expect(try context.fetch(.items(.incomeIsNonZero)).map(\.content).sorted() == ["High", "Mid"])
        #expect(try context.fetch(.items(.outgoIsBetween(min: 20, max: 80))).map(\.content) == ["Mid"])
        #expect(try context.fetch(.items(.repeatIDIs(first.repeatID))).map(\.content) == ["Low"])
    }
}
