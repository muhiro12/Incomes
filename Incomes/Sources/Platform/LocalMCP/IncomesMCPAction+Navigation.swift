import AppIntents
import Foundation
import MCP

extension IncomesMCPAction {
    static var openIncomes: Self {
        .init(
            "open_incomes",
            OpenIncomesIntent.self,
            [],
            .nonDestructive
        ) { input in
            try await input.access.open(.home)
            return .bool(true)
        }
    }

    static var openLedger: Self {
        .init(
            "open_ledger",
            OpenLedgerIntent.self,
            [.destination],
            .nonDestructive
        ) { input in
            try await input.access.open(.ledger(input.destination.id))
            return .bool(true)
        }
    }
}
