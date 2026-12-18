import AppIntents
import Foundation
import MCP

extension IncomesMCPAction {
    static var createLedger: Self {
        .init(
            "create_ledger",
            CreateLedgerIntent.self,
            [.name],
            .nonDestructive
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
            GetLedgerBalanceIntent.self,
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
            GetLedgersIntent.self,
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

    static var renameLedger: Self {
        .init(
            "rename_ledger",
            RenameLedgerIntent.self,
            [.destination, .name],
            .change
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
