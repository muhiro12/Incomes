import Foundation
@testable import IncomesLibrary
import Testing

struct IncomesRouteURLBuilderTests {
    @Test(arguments: [
        (IncomesRoute.month(year: 2_026, month: 4), "incomes://month/2026-04"),
        (.item("item-id"), "incomes://item?id=item-id"),
        (.yearlyDuplication, "incomes://yearly-duplication"),
        (.duplicateTags, "incomes://duplicate-tags"),
        (.orphanTags, "incomes://orphan-tags"),
        (.settingsSubscription, "incomes://settings/subscription"),
        (.settingsLicense, "incomes://settings/license"),
        (.settingsDebug, "incomes://settings/debug"),
        (.yearSummary(2_026), "incomes://year-summary/2026")
    ])
    func custom_scheme_uses_the_published_url(route: IncomesRoute, expected: String) {
        #expect(IncomesRouteURLBuilder.customSchemeURL(for: route)?.absoluteString == expected)
    }

    @Test
    func build_universal_link_url_for_search() {
        let route = IncomesRoute.search(query: "gas")
        let url = IncomesRouteURLBuilder.universalLinkURL(
            for: route,
            host: "muhiro12.github.io",
            appPathPrefix: "Incomes"
        )
        #expect(
            url?.absoluteString == "https://muhiro12.github.io/Incomes/search?q=gas"
        )
    }

    @Test
    func build_custom_universal_link_url_round_trips_with_matching_parser_settings() throws {
        let url = try #require(
            IncomesRouteURLBuilder.universalLinkURL(
                for: .search(query: "gas"),
                host: "example.com",
                appPathPrefix: "Budget"
            )
        )

        let route = IncomesRouteParser.parse(
            url: url,
            allowedUniversalLinkHosts: ["example.com"],
            universalLinkPathPrefix: "Budget"
        )

        #expect(route == .search(query: "gas"))
    }

    @Test
    func build_prefixless_universal_link_url_round_trips_with_matching_parser_settings() throws {
        let url = try #require(
            IncomesRouteURLBuilder.universalLinkURL(
                for: .search(query: "gas"),
                host: "example.com",
                appPathPrefix: ""
            )
        )

        let route = IncomesRouteParser.parse(
            url: url,
            allowedUniversalLinkHosts: ["example.com"],
            universalLinkPathPrefix: ""
        )

        #expect(url.absoluteString == "https://example.com/search?q=gas")
        #expect(route == .search(query: "gas"))
    }
}
