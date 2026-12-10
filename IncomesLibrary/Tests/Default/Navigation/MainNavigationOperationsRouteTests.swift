import Foundation
@testable import IncomesLibrary
import SwiftData
import Testing

struct MainNavigationOperationsRouteTests {
    let context: ModelContext

    init() {
        context = testContext
    }
}

extension MainNavigationOperationsRouteTests {
    @Test
    func execute_returns_settings_for_settings_route() throws {
        let outcome = try MainNavigationOperations.execute(
            route: .settings,
            context: context
        )

        switch outcome {
        case .settings:
            break
        case .destination,
             .settingsAnnouncements,
             .search,
             .settingsSubscription,
             .settingsLicense,
             .settingsDebug,
             .yearlyDuplication,
             .duplicateTags,
             .orphanTags,
             .itemDetail:
            Issue.record("Expected .settings outcome.")
        }
    }

    @Test
    func execute_returns_settings_subscription_for_settings_subscription_route() throws {
        let outcome = try MainNavigationOperations.execute(
            route: .settingsSubscription,
            context: context
        )

        switch outcome {
        case .settingsSubscription:
            break
        case .destination,
             .settingsAnnouncements,
             .search,
             .settings,
             .settingsLicense,
             .settingsDebug,
             .yearlyDuplication,
             .duplicateTags,
             .orphanTags,
             .itemDetail:
            Issue.record("Expected .settingsSubscription outcome.")
        }
    }

    @Test
    func execute_returns_settings_license_for_settings_license_route() throws {
        let outcome = try MainNavigationOperations.execute(
            route: .settingsLicense,
            context: context
        )

        switch outcome {
        case .settingsLicense:
            break
        case .destination,
             .settingsAnnouncements,
             .search,
             .settings,
             .settingsSubscription,
             .settingsDebug,
             .yearlyDuplication,
             .duplicateTags,
             .orphanTags,
             .itemDetail:
            Issue.record("Expected .settingsLicense outcome.")
        }
    }

    @Test
    func execute_returns_settings_debug_for_settings_debug_route() throws {
        let outcome = try MainNavigationOperations.execute(
            route: .settingsDebug,
            context: context
        )

        switch outcome {
        case .settingsDebug:
            break
        case .destination,
             .settingsAnnouncements,
             .search,
             .settings,
             .settingsSubscription,
             .settingsLicense,
             .yearlyDuplication,
             .duplicateTags,
             .orphanTags,
             .itemDetail:
            Issue.record("Expected .settingsDebug outcome.")
        }
    }

    @Test
    func execute_returns_year_summary_destination_for_year_summary_route() throws {
        let date = shiftedDate("2026-02-01T00:00:00Z")
        let item = try createItem(
            context: context,
            input: .init(date: date, content: "Saved", income: .zero, outgo: .zero, category: "")
        )
        let yearTag = try #require(item.year)
        let outcome = try MainNavigationOperations.execute(
            route: .yearSummary(2_026),
            context: context
        )

        switch outcome {
        case let .destination(yearTagID, selectedTag):
            #expect(yearTagID == yearTag.persistentModelID)
            let selectedTag = try #require(selectedTag)
            #expect(selectedTag.persistentModelID == yearTag.persistentModelID)
        case .search,
             .settings,
             .settingsSubscription,
             .settingsAnnouncements,
             .settingsLicense,
             .settingsDebug,
             .yearlyDuplication,
             .duplicateTags,
             .orphanTags,
             .itemDetail:
            Issue.record("Expected .destination outcome for year summary route.")
        }
    }

    @Test
    func execute_returns_yearly_duplication_for_yearly_duplication_route() throws {
        let outcome = try MainNavigationOperations.execute(
            route: .yearlyDuplication,
            context: context
        )

        switch outcome {
        case .yearlyDuplication:
            break
        case .destination,
             .settingsAnnouncements,
             .search,
             .settings,
             .settingsSubscription,
             .settingsLicense,
             .settingsDebug,
             .duplicateTags,
             .orphanTags,
             .itemDetail:
            Issue.record("Expected .yearlyDuplication outcome.")
        }
    }

    @Test
    func execute_returns_duplicate_tags_for_duplicate_tags_route() throws {
        let outcome = try MainNavigationOperations.execute(
            route: .duplicateTags,
            context: context
        )

        switch outcome {
        case .duplicateTags:
            break
        case .destination,
             .settingsAnnouncements,
             .search,
             .settings,
             .settingsSubscription,
             .settingsLicense,
             .settingsDebug,
             .yearlyDuplication,
             .orphanTags,
             .itemDetail:
            Issue.record("Expected .duplicateTags outcome.")
        }
    }

    @Test
    func execute_returns_orphan_tags_for_orphan_tags_route() throws {
        let outcome = try MainNavigationOperations.execute(
            route: .orphanTags,
            context: context
        )

        switch outcome {
        case .orphanTags:
            break
        case .destination,
             .settingsAnnouncements,
             .search,
             .settings,
             .settingsSubscription,
             .settingsLicense,
             .settingsDebug,
             .yearlyDuplication,
             .duplicateTags,
             .itemDetail:
            Issue.record("Expected .orphanTags outcome.")
        }
    }

    @Test
    func execute_returns_search_for_search_route() throws {
        let outcome = try MainNavigationOperations.execute(
            route: .search(query: "rent"),
            context: context
        )

        switch outcome {
        case let .search(query, predicate):
            #expect(query == "rent")
            #expect(predicate == nil)
        case .destination,
             .settingsAnnouncements,
             .settings,
             .settingsSubscription,
             .settingsLicense,
             .settingsDebug,
             .yearlyDuplication,
             .duplicateTags,
             .orphanTags,
             .itemDetail:
            Issue.record("Expected .search outcome.")
        }
    }

    @Test
    func execute_resolves_year_destination() throws {
        let date = shiftedDate("2026-02-01T00:00:00Z")
        let item = try createItem(
            context: context,
            input: .init(date: date, content: "Saved", income: .zero, outgo: .zero, category: "")
        )
        let yearTag = try #require(item.year)
        let outcome = try MainNavigationOperations.execute(
            route: .year(2_026),
            context: context
        )

        switch outcome {
        case let .destination(yearTagID, selectedTag):
            #expect(yearTagID == yearTag.persistentModelID)
            #expect(selectedTag == nil)
        case .search,
             .settings,
             .settingsSubscription,
             .settingsAnnouncements,
             .settingsLicense,
             .settingsDebug,
             .yearlyDuplication,
             .duplicateTags,
             .orphanTags,
             .itemDetail:
            Issue.record("Expected .destination outcome for year route.")
        }
    }

    @Test
    func execute_resolves_month_destination() throws {
        let date = shiftedDate("2026-02-01T00:00:00Z")
        let item = try createItem(
            context: context,
            input: .init(date: date, content: "Saved", income: .zero, outgo: .zero, category: "")
        )
        let yearTag = try #require(item.year)
        let yearMonthTag = try #require(item.tags?.first { $0.type == .yearMonth })
        let outcome = try MainNavigationOperations.execute(
            route: .month(year: 2_026, month: 2),
            context: context
        )

        switch outcome {
        case let .destination(yearTagID, selectedTag):
            #expect(yearTagID == yearTag.persistentModelID)
            let selectedTag = try #require(selectedTag)
            #expect(selectedTag.persistentModelID == yearMonthTag.persistentModelID)
        case .search,
             .settings,
             .settingsSubscription,
             .settingsAnnouncements,
             .settingsLicense,
             .settingsDebug,
             .yearlyDuplication,
             .duplicateTags,
             .orphanTags,
             .itemDetail:
            Issue.record("Expected .destination outcome for month route.")
        }
    }

    @Test
    func execute_resolves_home_destination_from_loader_state() throws {
        let date = Date.now
        let item = try createItem(
            context: context,
            input: .init(date: date, content: "Saved", income: .zero, outgo: .zero, category: "")
        )
        let yearTag = try #require(item.year)
        let yearMonthTag = try #require(item.tags?.first { $0.type == .yearMonth })
        let outcome = try MainNavigationOperations.execute(
            route: .home,
            context: context
        )

        switch outcome {
        case let .destination(yearTagID, selectedTag):
            #expect(yearTagID == yearTag.persistentModelID)
            let selectedTag = try #require(selectedTag)
            #expect(selectedTag.persistentModelID == yearMonthTag.persistentModelID)
        case .search,
             .settings,
             .settingsSubscription,
             .settingsAnnouncements,
             .settingsLicense,
             .settingsDebug,
             .yearlyDuplication,
             .duplicateTags,
             .orphanTags,
             .itemDetail:
            Issue.record("Expected .destination outcome for home route.")
        }
    }

    @Test
    func execute_returns_item_detail_for_item_route() throws {
        let item = try Item.create(
            context: context,
            values: .init(
                date: .now,
                content: "Rent",
                income: 1_000,
                outgo: 400,
                category: "Fixed",
                priority: 1
            ),
            repeatID: UUID()
        )
        let itemID = try PersistentIdentifierCoder.encode(item.id)
        let outcome = try MainNavigationOperations.execute(
            route: .item(itemID),
            context: context
        )

        switch outcome {
        case .itemDetail(let resolvedItemID):
            #expect(resolvedItemID == item.id)
        case .destination,
             .settingsAnnouncements,
             .search,
             .settings,
             .settingsSubscription,
             .settingsLicense,
             .settingsDebug,
             .yearlyDuplication,
             .duplicateTags,
             .orphanTags:
            Issue.record("Expected .itemDetail outcome for item route.")
        }
    }

    @Test
    func execute_falls_back_to_destination_for_invalid_item_route() throws {
        let outcome = try MainNavigationOperations.execute(
            route: .item("invalid"),
            context: context
        )

        switch outcome {
        case .destination:
            break
        case .search,
             .settings,
             .settingsSubscription,
             .settingsAnnouncements,
             .settingsLicense,
             .settingsDebug,
             .yearlyDuplication,
             .duplicateTags,
             .orphanTags,
             .itemDetail:
            Issue.record("Expected fallback .destination outcome for invalid item route.")
        }
    }
}
