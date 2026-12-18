import AppIntents
import Foundation
import MCP

extension IncomesMCPAction {
    static var openIncomes: Self {
        .init(
            "open_incomes",
            OpenIncomesIntent.title,
            [],
            .confirm
        ) { input in
            try await input.access.open(.home)
            return .bool(true)
        }
    }

    static var openIncomesRoute: Self {
        .init(
            "open_incomes_route",
            OpenIncomesRouteIntent.title,
            [.url],
            .confirm
        ) { input in
            try await input.access.open(input.route)
            return .bool(true)
        }
    }

    static var openLedger: Self {
        .init(
            "open_ledger",
            OpenLedgerIntent.title,
            [.destination],
            .confirm
        ) { input in
            try await input.access.open(.ledger(input.destination.id))
            return .bool(true)
        }
    }
}
