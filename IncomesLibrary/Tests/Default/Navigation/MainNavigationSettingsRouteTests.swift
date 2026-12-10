import Foundation
@testable import IncomesLibrary
import SwiftData
import Testing

struct MainNavigationSettingsRouteTests {
    let context = testContext

    @Test
    func notificationSettingsLinkOpensTheNotificationPreferences() throws {
        let url = try #require(URL(string: "incomes://settings/notifications"))
        let route = try #require(IncomesRouteParser.parse(url: url))
        let selected = LedgerIdentifier(rawValue: "travel")
        #expect(MainNavigationOperations.ledgerIdentifier(
            forExternalRoute: route, context: context, currentLedgerIdentifier: selected
        ) == selected)
        #expect(MainNavigationOperations.ledgerIdentifier(
            forExternalRoute: route, context: context, currentLedgerIdentifier: .unassigned
        ) == .unassigned)
        let outcome = try MainNavigationOperations.execute(route: route, context: context)
        guard case .settingsNotifications = outcome else {
            Issue.record("Expected notification settings")
            return
        }
    }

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
             .settingsNotifications,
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
             .settingsNotifications,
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
             .settingsNotifications,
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
             .settingsNotifications,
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
}
