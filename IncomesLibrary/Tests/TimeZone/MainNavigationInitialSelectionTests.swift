import Foundation
@testable import IncomesLibrary
import Testing

@Suite(.serialized)
struct MainNavigationInitialSelectionTests {
    @Test
    func launchPrefersTheLocalMonthWhenItHasItems() throws {
        let previousTimeZone = TimeZone.ReferenceType.default
        TimeZone.ReferenceType.default = try #require(TimeZone(identifier: "Asia/Tokyo"))
        defer {
            TimeZone.ReferenceType.default = previousTimeZone
        }

        let context = testContext
        let launchDate = isoDate("2026-12-01T08:03:00+09:00")
        let savedMonth = IncomesRoute.month(year: 2_026, month: 11)
        _ = try createItem(
            context: context,
            input: .init(
                date: isoDate("2026-11-15T12:00:00+09:00"),
                content: "November",
                income: 1,
                outgo: .zero,
                category: ""
            )
        )
        let fallback = try MainNavigationOperations.initialSelection(
            context: context,
            restoredRoute: savedMonth,
            date: launchDate
        )
        #expect(fallback.selectedTag?.name == "202611")

        let december = try createItem(
            context: context,
            input: .init(
                date: launchDate,
                content: "December",
                income: 1,
                outgo: .zero,
                category: ""
            )
        )
        let selection = try MainNavigationOperations.initialSelection(
            context: context,
            restoredRoute: savedMonth,
            date: launchDate
        )
        #expect(selection.yearTagID == december.tags?.first { $0.type == .year }?.persistentModelID)
        #expect(selection.selectedTag?.name == "202612")
    }
}
