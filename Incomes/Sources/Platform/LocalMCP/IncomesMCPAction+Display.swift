import AppIntents
import Foundation
import MCP

extension IncomesMCPAction {
    static var createAndShowItem: Self {
        .init(
            "create_and_show_item",
            CreateAndShowItemIntent.self,
            [.date, .content, .income, .outgo, .category, .repeatCount, .ledger],
            .nonDestructive
        ) { input in
            let intent = CreateItemIntent()
            intent.modelContainer = input.context.container
            intent.notificationService = input.services.notificationService
            intent.logging = input.services.logging
            intent.date = try input.date
            intent.content = try input.string(.content)
            intent.income = try input.amount(.income)
            intent.outgo = try input.amount(.outgo)
            intent.category = try input.string(.category)
            intent.repeatCount = try input.integer(.repeatCount)
            intent.ledger = try input.ledger
            let result = try await intent.perform()
            let value = result.value
            try input.access.show(value.map { [$0] } ?? [], as: .item, context: input.context)
            return value.map(IncomesMCPOutput.item) ?? .null
        }
    }

    static var showCharts: Self {
        .init(
            "show_charts",
            ShowChartsIntent.self,
            [.date, .ledger],
            .nonDestructive
        ) { input in
            let intent = GetItemsIntent()
            intent.modelContainer = input.context.container
            intent.date = try input.date
            intent.ledger = try input.ledger
            let result = try intent.perform()
            let value = result.value
            try input.access.show(value ?? [], as: .charts, context: input.context)
            return .array((value ?? []).map(IncomesMCPOutput.item))
        }
    }

    static var showItems: Self {
        .init(
            "show_items",
            ShowItemsIntent.self,
            [.date, .ledger],
            .nonDestructive
        ) { input in
            let intent = GetItemsIntent()
            intent.modelContainer = input.context.container
            intent.date = try input.date
            intent.ledger = try input.ledger
            let result = try intent.perform()
            let value = result.value
            try input.access.show(value ?? [], as: .list, context: input.context)
            return .array((value ?? []).map(IncomesMCPOutput.item))
        }
    }

    static var showNextItem: Self {
        .init(
            "show_next_item",
            ShowNextItemIntent.self,
            [.date, .ledger],
            .nonDestructive
        ) { input in
            let intent = GetNextItemIntent()
            intent.modelContainer = input.context.container
            intent.date = try input.date
            intent.ledger = try input.ledger
            let result = try intent.perform()
            let value: ItemEntity? = result.value.flatMap(\.self)
            try input.access.show(value.map { [$0] } ?? [], as: .item, context: input.context)
            return value.map(IncomesMCPOutput.item) ?? .null
        }
    }

    static var showNextItems: Self {
        .init(
            "show_next_items",
            ShowNextItemsIntent.self,
            [.date, .ledger],
            .nonDestructive
        ) { input in
            let intent = GetNextItemsIntent()
            intent.modelContainer = input.context.container
            intent.date = try input.date
            intent.ledger = try input.ledger
            let result = try intent.perform()
            let value = result.value
            try input.access.show(value ?? [], as: .list, context: input.context)
            return .array((value ?? []).map(IncomesMCPOutput.item))
        }
    }

    static var showPreviousItem: Self {
        .init(
            "show_previous_item",
            ShowPreviousItemIntent.self,
            [.date, .ledger],
            .nonDestructive
        ) { input in
            let intent = GetPreviousItemIntent()
            intent.modelContainer = input.context.container
            intent.date = try input.date
            intent.ledger = try input.ledger
            let result = try intent.perform()
            let value: ItemEntity? = result.value.flatMap(\.self)
            try input.access.show(value.map { [$0] } ?? [], as: .item, context: input.context)
            return value.map(IncomesMCPOutput.item) ?? .null
        }
    }

    static var showPreviousItems: Self {
        .init(
            "show_previous_items",
            ShowPreviousItemsIntent.self,
            [.date, .ledger],
            .nonDestructive
        ) { input in
            let intent = GetPreviousItemsIntent()
            intent.modelContainer = input.context.container
            intent.date = try input.date
            intent.ledger = try input.ledger
            let result = try intent.perform()
            let value = result.value
            try input.access.show(value ?? [], as: .list, context: input.context)
            return .array((value ?? []).map(IncomesMCPOutput.item))
        }
    }

    static var showRecentItem: Self {
        .init(
            "show_recent_item",
            ShowRecentItemIntent.self,
            [.ledger],
            .nonDestructive
        ) { input in
            let intent = GetPreviousItemIntent()
            intent.modelContainer = input.context.container
            intent.date = .now
            intent.ledger = try input.ledger
            let result = try intent.perform()
            let value: ItemEntity? = result.value.flatMap(\.self)
            try input.access.show(value.map { [$0] } ?? [], as: .item, context: input.context)
            return value.map(IncomesMCPOutput.item) ?? .null
        }
    }

    static var showRecentItems: Self {
        .init(
            "show_recent_items",
            ShowRecentItemsIntent.self,
            [.ledger],
            .nonDestructive
        ) { input in
            let intent = GetPreviousItemsIntent()
            intent.modelContainer = input.context.container
            intent.date = .now
            intent.ledger = try input.ledger
            let result = try intent.perform()
            let value = result.value
            try input.access.show(value ?? [], as: .list, context: input.context)
            return .array((value ?? []).map(IncomesMCPOutput.item))
        }
    }

    static var showThisMonthCharts: Self {
        .init(
            "show_this_month_charts",
            ShowThisMonthChartsIntent.self,
            [.ledger],
            .nonDestructive
        ) { input in
            let intent = GetItemsIntent()
            intent.modelContainer = input.context.container
            intent.date = .now
            intent.ledger = try input.ledger
            let result = try intent.perform()
            let value = result.value
            try input.access.show(value ?? [], as: .charts, context: input.context)
            return .array((value ?? []).map(IncomesMCPOutput.item))
        }
    }

    static var showThisMonthItems: Self {
        .init(
            "show_this_month_items",
            ShowThisMonthItemsIntent.self,
            [.ledger],
            .nonDestructive
        ) { input in
            let intent = GetItemsIntent()
            intent.modelContainer = input.context.container
            intent.date = .now
            intent.ledger = try input.ledger
            let result = try intent.perform()
            let value = result.value
            try input.access.show(value ?? [], as: .list, context: input.context)
            return .array((value ?? []).map(IncomesMCPOutput.item))
        }
    }

    static var showUpcomingItem: Self {
        .init(
            "show_upcoming_item",
            ShowUpcomingItemIntent.self,
            [.ledger],
            .nonDestructive
        ) { input in
            let intent = GetNextItemIntent()
            intent.modelContainer = input.context.container
            intent.date = .now
            intent.ledger = try input.ledger
            let result = try intent.perform()
            let value: ItemEntity? = result.value.flatMap(\.self)
            try input.access.show(value.map { [$0] } ?? [], as: .item, context: input.context)
            return value.map(IncomesMCPOutput.item) ?? .null
        }
    }

    static var showUpcomingItems: Self {
        .init(
            "show_upcoming_items",
            ShowUpcomingItemsIntent.self,
            [.ledger],
            .nonDestructive
        ) { input in
            let intent = GetNextItemsIntent()
            intent.modelContainer = input.context.container
            intent.date = .now
            intent.ledger = try input.ledger
            let result = try intent.perform()
            let value = result.value
            try input.access.show(value ?? [], as: .list, context: input.context)
            return .array((value ?? []).map(IncomesMCPOutput.item))
        }
    }
}
