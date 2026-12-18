import AppIntents
import Foundation
import MCP

extension IncomesMCPAction {
    static var createItem: Self {
        .init(
            "create_item",
            CreateItemIntent.title,
            [.date, .content, .income, .outgo, .category, .repeatCount, .ledger],
            .confirm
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
            return value.map(IncomesMCPOutput.item) ?? .null
        }
    }

    static var createScheduledItem: Self {
        .init(
            "create_scheduled_item",
            CreateScheduledItemIntent.title,
            [.date, .content, .income, .outgo, .category, .priority, .repeatMonths, .ledger],
            .confirm
        ) { input in
            let intent = CreateScheduledItemIntent()
            intent.modelContainer = input.context.container
            intent.notificationService = input.services.notificationService
            intent.logging = input.services.logging
            intent.date = try input.date
            intent.content = try input.string(.content)
            intent.income = try input.amount(.income)
            intent.outgo = try input.amount(.outgo)
            intent.category = try input.string(.category)
            intent.priority = try input.integer(.priority)
            intent.repeatMonths = try input.string(.repeatMonths)
            intent.ledger = try input.ledger
            let result = try await intent.perform()
            let value = result.value
            return value.map(IncomesMCPOutput.item) ?? .null
        }
    }

    static var deleteItem: Self {
        .init(
            "delete_item",
            DeleteItemIntent.title,
            [.item],
            .confirm
        ) { input in
            let intent = DeleteItemIntent()
            intent.modelContainer = input.context.container
            intent.notificationService = input.services.notificationService
            intent.logging = input.services.logging
            intent.item = try input.item
            _ = try await intent.perform()
            return .bool(true)
        }
    }

    static var recalculateBalances: Self {
        .init(
            "recalculate_balances",
            RecalculateBalancesIntent.title,
            [.date, .ledger],
            .confirm
        ) { input in
            let intent = RecalculateBalancesIntent()
            intent.modelContainer = input.context.container
            intent.logging = input.services.logging
            intent.date = try input.date
            intent.ledger = try input.ledger
            _ = try await intent.perform()
            return .bool(true)
        }
    }

    static var updateItem: Self {
        .init(
            "update_item",
            UpdateItemIntent.title,
            [.item, .date, .content, .income, .outgo, .category, .priority, .scope],
            .confirm
        ) { input in
            let intent = UpdateItemIntent()
            intent.modelContainer = input.context.container
            intent.notificationService = input.services.notificationService
            intent.logging = input.services.logging
            intent.item = try input.item
            intent.date = try input.date
            intent.content = try input.string(.content)
            intent.income = try input.amount(.income)
            intent.outgo = try input.amount(.outgo)
            intent.category = try input.string(.category)
            intent.priority = try input.integer(.priority)
            intent.scope = try input.choice(.scope)
            let result = try await intent.perform(reviewedScope: input.reviewedScope)
            let value = result.value
            return value.map(IncomesMCPOutput.item) ?? .null
        }
    }
}
