import Foundation
@testable import IncomesLibrary
import Testing

extension ItemOperationsTest {
    @Test("fetch, first and count use the same amount and date predicate", arguments: timeZones)
    func fetchWithAmountAndDatePredicate(_ timeZone: TimeZone) throws {
        TimeZone.ReferenceType.default = timeZone

        _ = try createTestItem(
            input: .init(
                date: isoDate("2024-01-01T00:00:00Z"),
                content: "Food",
                income: 0,
                outgo: 500,
                category: "Food",
                priority: 0
            )
        )
        _ = try createTestItem(
            input: .init(
                date: isoDate("2024-01-01T00:00:00Z"),
                content: "Transport",
                income: 0,
                outgo: 300,
                category: "Transport",
                priority: 0
            )
        )
        let predicate = ItemPredicate.outgoIsGreaterThanOrEqualTo(
            amount: 400,
            onOrAfter: isoDate("2024-01-01T00:00:00Z")
        )
        let descriptor = ItemFetchDescriptor.items(predicate)
        #expect(try context.fetch(descriptor).map(\.content) == ["Food"])
        #expect(try context.fetchFirst(descriptor)?.content == "Food")
        #expect(try context.fetchCount(descriptor) == 1)
    }
}
