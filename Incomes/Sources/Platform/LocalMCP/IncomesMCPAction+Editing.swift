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
}
