import Foundation
@testable import IncomesLibrary
import Testing

struct IncomesRouteParserTests {
    @Test(arguments: [
        ("incomes://year/2026", IncomesRoute.year(2_026)),
        ("incomes://month/202602", .month(year: 2_026, month: 2)),
        ("incomes://month/2026-12", .month(year: 2_026, month: 12)),
        ("incomes://month/2026/02", .month(year: 2_026, month: 2)),
        ("incomes://item?id=item-id", .item("item-id")),
        ("incomes://item/item-id", .item("item-id")),
        ("incomes://settings", .settings),
        ("incomes://settings/subscription", .settingsSubscription),
        ("incomes://settings/license", .settingsLicense),
        ("incomes://settings/debug", .settingsDebug),
        ("incomes://year-summary/2026", .yearSummary(2_026)),
        ("incomes://yearly-duplication", .yearlyDuplication),
        ("incomes://duplicate-tags", .duplicateTags),
        ("incomes://orphan-tags", .orphanTags),
        ("https://muhiro12.github.io/Incomes/month/2026-01", .month(year: 2_026, month: 1)),
        ("https://muhiro12.github.io/Incomes/month/2026/02", .month(year: 2_026, month: 2)),
        ("https://muhiro12.github.io/year/2025", .year(2_025)),
        ("https://muhiro12.github.io/Incomes/item?id=item-id", .item("item-id")),
        ("https://muhiro12.github.io/Incomes/item/item-id", .item("item-id")),
        ("incomes://search?q=rent", .search(query: "rent")),
        ("incomes://search", .search(query: nil))
    ])
    func parses_published_urls(value: String, expected: IncomesRoute) {
        #expect(IncomesRouteParser.parse(url: testURL(value)) == expected)
    }

    @Test(
        arguments: [
            "https://example.com/Incomes/settings",
            "incomes://month/2026-13",
            "incomes://month/2026/13",
            "https://muhiro12.github.io/Incomes/month/2026/13",
            "incomes://v1/month/2026-01",
            "https://muhiro12.github.io/Incomes/v1/month/2026-01",
            "incomes://item",
            "https://muhiro12.github.io/Incomes/item",
            "incomes://item?id=",
            "https://muhiro12.github.io/Incomes/item?id=",

            "incomes://home/extra", "incomes://settings/subscription/extra",
            "incomes://year-summary/2026/extra", "incomes://yearly-duplication/extra",
            "incomes://duplicate-tags/extra", "incomes://orphan-tags/extra",
            "incomes://year/2026/extra", "incomes://month/2026-02/extra",
            "incomes://month/2026/02/extra", "incomes://item/item-id/extra",
            "incomes://search/extra?q=rent",
            "https://muhiro12.github.io/Incomes/month/2026/02/extra"
        ]
    )
    func rejects_invalid_urls(
        value: String
    ) {
        let route = IncomesRouteParser.parse(url: testURL(value))
        #expect(route == nil)
    }

    @Test
    func parse_defaults_to_home_when_no_destination() {
        let customSchemeRoute = IncomesRouteParser.parse(
            url: testURL("incomes://")
        )
        let universalLinkRoute = IncomesRouteParser.parse(
            url: testURL("https://muhiro12.github.io/Incomes")
        )
        #expect(customSchemeRoute == .home)
        #expect(universalLinkRoute == .home)
    }

    private func testURL(_ value: String) -> URL {
        guard let url = URL(string: value) else {
            Issue.record("Invalid test URL: \(value)")
            return URL(fileURLWithPath: "/")
        }
        return url
    }
}
