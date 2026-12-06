import Foundation
@testable import IncomesLibrary
import Testing

extension ItemOperationsTests {
    // MARK: - Fetch items

    @Test
    func same_day_fetch_and_comparable_sort_by_priority_then_descending_name() throws {
        let date = shiftedDate("2000-01-01T12:00:00Z")
        let rows = [("D", 2), ("A", 0), ("C", 1), ("B", 0)]
        let items = try rows.map { name, priority in
            try Item.create(
                context: context,
                values: .init(date: date, content: name, income: 0, outgo: 10, category: "Test", priority: priority),
                repeatID: UUID()
            )
        }

        let expected = ["B", "A", "C", "D"]
        #expect(items.sorted().map(\.content) == expected)
        #expect(try context.fetch(.items(.all, order: .reverse)).map(\.content) == expected)
    }

    @Test
    func items_returns_all_items() throws {
        _ = try createItem(
            context: context,
            input: .init(
                date: shiftedDate("2000-01-01T12:00:00Z"),
                content: "Old",
                income: 100,
                outgo: 0,
                category: "Test",
                priority: 0
            ),
            repeatCount: 1
        )
        _ = try createItem(
            context: context,
            input: .init(
                date: shiftedDate("2000-02-01T12:00:00Z"),
                content: "New",
                income: 200,
                outgo: 0,
                category: "Test",
                priority: 0
            ),
            repeatCount: 1
        )

        let items = try ItemQueryOperations.items(context: context)

        #expect(items.map(\.content) == ["New", "Old"])
    }

    @Test
    func items_returns_items_for_month() throws {
        _ = try createItem(
            context: context,
            input: .init(
                date: shiftedDate("2000-01-05T12:00:00Z"),
                content: "January",
                income: 100,
                outgo: 0,
                category: "Test",
                priority: 0
            ),
            repeatCount: 1
        )
        _ = try createItem(
            context: context,
            input: .init(
                date: shiftedDate("2000-02-10T12:00:00Z"),
                content: "February",
                income: 200,
                outgo: 0,
                category: "Test",
                priority: 0
            ),
            repeatCount: 1
        )
        let januaryItems = try ItemQueryOperations.items(
            context: context,
            date: shiftedDate("2000-01-15T00:00:00Z")
        )
        #expect(januaryItems.count == 1)
        #expect(januaryItems.first?.content == "January")

        let februaryItems = try ItemQueryOperations.items(
            context: context,
            date: shiftedDate("2000-02-20T00:00:00Z")
        )
        #expect(februaryItems.count == 1)
        #expect(februaryItems.first?.content == "February")
    }

    @Test
    func items_returns_month_items_in_descending_order() throws {
        _ = try createItem(
            context: context,
            input: .init(
                date: shiftedDate("2000-03-01T12:00:00Z"),
                content: "A",
                income: 10,
                outgo: 0,
                category: "Test",
                priority: 0
            ),
            repeatCount: 1
        )
        _ = try createItem(
            context: context,
            input: .init(
                date: shiftedDate("2000-03-10T12:00:00Z"),
                content: "B",
                income: 20,
                outgo: 0,
                category: "Test",
                priority: 0
            ),
            repeatCount: 1
        )
        let items = try ItemQueryOperations.items(
            context: context,
            date: shiftedDate("2000-03-15T00:00:00Z")
        )
        #expect(items.count == 2)
        #expect(items[0].content == "B")
        #expect(items[1].content == "A")
    }

    @Test
    func items_returns_items_for_encoded_identifiers() throws {
        let firstItem = try createItem(
            context: context,
            input: .init(
                date: shiftedDate("2000-01-01T12:00:00Z"),
                content: "A",
                income: 100,
                outgo: 0,
                category: "Test",
                priority: 0
            ),
            repeatCount: 1
        )
        _ = try createItem(
            context: context,
            input: .init(
                date: shiftedDate("2000-01-02T12:00:00Z"),
                content: "B",
                income: 200,
                outgo: 0,
                category: "Test",
                priority: 0
            ),
            repeatCount: 1
        )
        let thirdItem = try createItem(
            context: context,
            input: .init(
                date: shiftedDate("2000-01-03T12:00:00Z"),
                content: "C",
                income: 300,
                outgo: 0,
                category: "Test",
                priority: 0
            ),
            repeatCount: 1
        )
        let encodedIdentifiers = try [firstItem, thirdItem].map { item in
            try PersistentIdentifierCoder.encode(item.id)
        }

        let items = try ItemQueryOperations.items(
            context: context,
            encodedIdentifiers: encodedIdentifiers
        )

        #expect(Set(items.map(\.content)) == ["A", "C"])
    }

    @Test
    func items_returns_items_matching_content() throws {
        _ = try createItem(
            context: context,
            input: .init(
                date: shiftedDate("2000-01-01T12:00:00Z"),
                content: "Coffee",
                income: 100,
                outgo: 0,
                category: "Test",
                priority: 0
            ),
            repeatCount: 1
        )
        _ = try createItem(
            context: context,
            input: .init(
                date: shiftedDate("2000-01-02T12:00:00Z"),
                content: "Lunch",
                income: 200,
                outgo: 0,
                category: "Test",
                priority: 0
            ),
            repeatCount: 1
        )
        _ = try createItem(
            context: context,
            input: .init(
                date: shiftedDate("2000-01-03T12:00:00Z"),
                content: "Coffee Beans",
                income: 300,
                outgo: 0,
                category: "Test",
                priority: 0
            ),
            repeatCount: 1
        )

        let items = try ItemQueryOperations.items(
            context: context,
            matchingContent: "Coffee"
        )

        #expect(Set(items.map(\.content)) == ["Coffee", "Coffee Beans"])
    }
}
