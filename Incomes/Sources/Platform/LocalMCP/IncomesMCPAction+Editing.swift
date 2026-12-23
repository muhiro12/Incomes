import AppIntents
import Foundation
import MCP

extension IncomesMCPAction {
    static var createItem: Self {
        .init(
            "create_item",
            CreateItemIntent.self,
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
            return value.map(IncomesMCPOutput.item) ?? .null
        }
    }

    static var updateItem: Self {
        .init(
            "update_item",
            UpdateItemIntent.self,
            [.item, .revision, .date.optional, .content.optional, .income.optional,
             .outgo.optional, .category.optional, .priority],
            .change,
            detail: "Change only supplied fields on one item. This detaches it from any repeat series."
        ) { input in
            let intent = UpdateItemIntent()
            intent.modelContainer = input.context.container
            intent.notificationService = input.services.notificationService
            intent.logging = input.services.logging
            intent.item = try input.currentItem
            intent.date = try input.arguments["date"].map { _ in try input.date }
            intent.content = input.arguments["content"]?.stringValue
            intent.income = try input.arguments["income"].map { _ in try input.amount(.income) }
            intent.outgo = try input.arguments["outgo"].map { _ in try input.amount(.outgo) }
            intent.category = input.arguments["category"]?.stringValue
            intent.priority = input.arguments["priority"]?.intValue
            do {
                let result = try await intent.perform(confirm: nil)
                return result.value.map(IncomesMCPOutput.item) ?? .null
            } catch ItemError.noItemChanges {
                throw MCPError.invalidParams("Change at least one item field.")
            }
        }
    }

    static var deleteItem: Self {
        .init(
            "delete_item",
            DeleteItemIntent.self,
            [.item, .revision],
            .change,
            detail: "Permanently delete this one item. Other occurrences remain."
        ) { input in
            let intent = DeleteItemIntent()
            intent.modelContainer = input.context.container
            intent.notificationService = input.services.notificationService
            intent.logging = input.services.logging
            intent.item = try input.currentItem
            _ = try await intent.perform(confirm: nil)
            return .bool(true)
        }
    }
}
