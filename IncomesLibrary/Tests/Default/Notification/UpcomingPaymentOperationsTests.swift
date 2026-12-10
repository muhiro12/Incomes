//
//  UpcomingPaymentOperationsTests.swift
//  IncomesLibraryTests
//
//  Created by Hiromu Nakano on 2025/10/11.
//

import Foundation
@testable import IncomesLibrary
import SwiftData
import Testing

struct UpcomingPaymentOperationsTests {
    let context: ModelContext

    init() {
        context = testContext
    }

    @Test
    func paymentPermissionRequiresTenItemsAndASchedulablePayment() throws {
        let now = shiftedDate("2024-01-01T00:00:00Z")
        var settings = NotificationSettings()
        settings.thresholdAmount = 500
        func add(outgo: Decimal, ledgerIdentifier: LedgerIdentifier = .default) throws {
            _ = try createItem(
                context: context,
                input: .init(
                    date: shiftedDate("2024-01-20T00:00:00Z"),
                    content: "Plan",
                    income: .zero,
                    outgo: outgo,
                    category: "Bills",
                    priority: 0,
                    ledgerIdentifier: ledgerIdentifier
                )
            )
        }
        let other = try LedgerOperations.create(context: context, name: "Savings")
        for _ in 0..<8 {
            try add(outgo: 1)
        }
        try add(outgo: 500, ledgerIdentifier: other.id)
        try add(outgo: 500)
        #expect(try !UpcomingPaymentOperations.canRequestPermission(context: context, settings: settings, now: now))
        try add(outgo: 1)
        #expect(try UpcomingPaymentOperations.canRequestPermission(context: context, settings: settings, now: now))
        settings.thresholdAmount = 501
        #expect(try !UpcomingPaymentOperations.canRequestPermission(context: context, settings: settings, now: now))
    }

    @Test
    func build_returns_empty_when_disabled() throws {
        _ = try createItem(
            context: context,
            input: .init(
                date: shiftedDate("2024-01-10T00:00:00Z"),
                content: "Rent",
                income: .zero,
                outgo: 1_000,
                category: "Housing",
                priority: 0
            ),
            repeatCount: 1
        )

        var settings = NotificationSettings()
        settings.isEnabled = false

        let plans = try UpcomingPaymentOperations.build(
            context: context,
            settings: settings,
            now: shiftedDate("2024-01-01T00:00:00Z")
        )

        #expect(plans.isEmpty)
    }

    @Test
    func build_returns_planned_payment_with_expected_date() throws {
        let item = try createItem(
            context: context,
            input: .init(
                date: shiftedDate("2024-01-10T00:00:00Z"),
                content: "Insurance",
                income: .zero,
                outgo: 800,
                category: "Bills",
                priority: 0
            ),
            repeatCount: 1
        )

        var settings = NotificationSettings()
        settings.isEnabled = true
        settings.thresholdAmount = 500
        settings.daysBeforeDueDate = 2
        settings.notifyTime = try #require(
            Calendar.current.date(
                bySettingHour: 9,
                minute: 30,
                second: 0,
                of: shiftedDate("2024-01-01T00:00:00Z")
            )
        )

        let plans = try UpcomingPaymentOperations.build(
            context: context,
            settings: settings,
            now: shiftedDate("2024-01-01T00:00:00Z")
        )

        let plan = try #require(plans.first)
        let plannedDate = try #require(
            Calendar.current.date(
                byAdding: .day,
                value: -2,
                to: item.localDate
            )
        )
        let expectedDate = try #require(
            Calendar.current.date(
                bySettingHour: 9,
                minute: 30,
                second: 0,
                of: plannedDate
            )
        )

        #expect(plan.item.id == item.id)
        #expect(plan.notifyDate == expectedDate)
    }

    @Test
    func build_excludes_items_when_notification_date_is_not_future() throws {
        _ = try createItem(
            context: context,
            input: .init(
                date: shiftedDate("2024-01-11T00:00:00Z"),
                content: "Past Notice",
                income: .zero,
                outgo: 600,
                category: "Bills",
                priority: 0
            ),
            repeatCount: 1
        )
        _ = try createItem(
            context: context,
            input: .init(
                date: shiftedDate("2024-01-20T00:00:00Z"),
                content: "Future Notice",
                income: .zero,
                outgo: 600,
                category: "Bills",
                priority: 0
            ),
            repeatCount: 1
        )

        var settings = NotificationSettings()
        settings.isEnabled = true
        settings.thresholdAmount = 500
        settings.daysBeforeDueDate = 1
        settings.notifyTime = try #require(
            Calendar.current.date(
                bySettingHour: 9,
                minute: 0,
                second: 0,
                of: shiftedDate("2024-01-01T00:00:00Z")
            )
        )

        let plans = try UpcomingPaymentOperations.build(
            context: context,
            settings: settings,
            now: shiftedDate("2024-01-10T10:00:00Z")
        )

        #expect(plans.count == 1)
        #expect(plans.first?.item.content == "Future Notice")
    }
}
