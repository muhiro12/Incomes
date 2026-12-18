import AppIntents
import Foundation
import MCP

extension IncomesMCPAction {
    static var assignUnassignedItems: Self {
        .init(
            "assign_unassigned_items",
            AssignUnassignedItemsIntent.title,
            [.items, .destination],
            .confirm
        ) { input in
            let intent = AssignUnassignedItemsIntent()
            intent.modelContainer = input.context.container
            intent.notificationService = input.services.notificationService
            intent.logging = input.services.logging
            intent.items = try input.items
            intent.ledger = try input.destination
            let warning = String(localized: AssignUnassignedItemsIntent.warning)
            _ = try await intent.perform { try await input.access.confirm(warning) }
            return .bool(true)
        }
    }

    static var createLedger: Self {
        .init(
            "create_ledger",
            CreateLedgerIntent.title,
            [.name],
            .confirm
        ) { input in
            let intent = CreateLedgerIntent()
            intent.modelContainer = input.context.container
            intent.name = try input.string(.name)
            let warning = String(localized: CreateLedgerIntent.warning)
            let result = try await intent.perform { try await input.access.confirm(warning) }
            let value = result.value
            return value.map(IncomesMCPOutput.ledger) ?? .null
        }
    }

    static var getLedgerBalance: Self {
        .init(
            "get_ledger_balance",
            GetLedgerBalanceIntent.title,
            [.ledger],
            .read
        ) { input in
            let intent = GetLedgerBalanceIntent()
            intent.modelContainer = input.context.container
            intent.ledger = try input.ledger
            let result = try intent.perform()
            let value = result.value
            return value.map(IncomesMCPOutput.amount) ?? .null
        }
    }

    static var getLedgers: Self {
        .init(
            "get_ledgers",
            GetLedgersIntent.title,
            [],
            .read
        ) { input in
            let intent = GetLedgersIntent()
            intent.modelContainer = input.context.container
            let result = try intent.perform()
            let value = result.value
            return .array((value ?? []).map(IncomesMCPOutput.ledger))
        }
    }

    static var getUnassignedItems: Self {
        .init(
            "get_unassigned_items",
            GetUnassignedItemsIntent.title,
            [],
            .read
        ) { input in
            let intent = GetUnassignedItemsIntent()
            intent.modelContainer = input.context.container
            let result = try intent.perform()
            let value = result.value
            return .array((value ?? []).map(IncomesMCPOutput.item))
        }
    }

    static var renameLedger: Self {
        .init(
            "rename_ledger",
            RenameLedgerIntent.title,
            [.destination, .name],
            .confirm
        ) { input in
            let intent = RenameLedgerIntent()
            intent.modelContainer = input.context.container
            intent.ledger = try input.destination
            intent.name = try input.string(.name)
            let result = try await intent.perform()
            let value = result.value
            return value.map(IncomesMCPOutput.ledger) ?? .null
        }
    }
}
