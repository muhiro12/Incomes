import AppIntents
import Foundation
import MCP

extension IncomesMCPAction {
    static var getAllItemsCount: Self {
        .init(
            "get_all_items_count",
            GetAllItemsCountIntent.title,
            [.ledger],
            .read
        ) { input in
            let intent = GetAllItemsCountIntent()
            intent.modelContainer = input.context.container
            intent.ledger = try input.ledger
            let result = try intent.perform()
            let value = result.value
            return value.map(MCP.Value.int) ?? .null
        }
    }

    static var getItems: Self {
        .init(
            "get_items",
            GetItemsIntent.title,
            [.date, .ledger],
            .read
        ) { input in
            let intent = GetItemsIntent()
            intent.modelContainer = input.context.container
            intent.date = try input.date
            intent.ledger = try input.ledger
            let result = try intent.perform()
            let value = result.value
            return .array((value ?? []).map(IncomesMCPOutput.item))
        }
    }

    static var getNextItemContent: Self {
        .init(
            "get_next_item_content",
            GetNextItemContentIntent.title,
            [.date, .ledger],
            .read
        ) { input in
            let intent = GetNextItemContentIntent()
            intent.modelContainer = input.context.container
            intent.date = try input.date
            intent.ledger = try input.ledger
            let result = try intent.perform()
            let value: String? = result.value.flatMap(\.self)
            return value.map(MCP.Value.string) ?? .null
        }
    }

    static var getNextItemDate: Self {
        .init(
            "get_next_item_date",
            GetNextItemDateIntent.title,
            [.date, .ledger],
            .read
        ) { input in
            let intent = GetNextItemDateIntent()
            intent.modelContainer = input.context.container
            intent.date = try input.date
            intent.ledger = try input.ledger
            let result = try intent.perform()
            let value: Date? = result.value.flatMap(\.self)
            return value.map(IncomesMCPOutput.date) ?? .null
        }
    }

    static var getNextItem: Self {
        .init(
            "get_next_item",
            GetNextItemIntent.title,
            [.date, .ledger],
            .read
        ) { input in
            let intent = GetNextItemIntent()
            intent.modelContainer = input.context.container
            intent.date = try input.date
            intent.ledger = try input.ledger
            let result = try intent.perform()
            let value: ItemEntity? = result.value.flatMap(\.self)
            return value.map(IncomesMCPOutput.item) ?? .null
        }
    }

    static var getNextItemNetIncome: Self {
        .init(
            "get_next_item_net_income",
            GetNextItemNetIncomeIntent.title,
            [.date, .ledger],
            .read
        ) { input in
            let intent = GetNextItemNetIncomeIntent()
            intent.modelContainer = input.context.container
            intent.date = try input.date
            intent.ledger = try input.ledger
            let result = try intent.perform()
            let value: IntentCurrencyAmount? = result.value.flatMap(\.self)
            return value.map(IncomesMCPOutput.amount) ?? .null
        }
    }

    static var getNextItems: Self {
        .init(
            "get_next_items",
            GetNextItemsIntent.title,
            [.date, .ledger],
            .read
        ) { input in
            let intent = GetNextItemsIntent()
            intent.modelContainer = input.context.container
            intent.date = try input.date
            intent.ledger = try input.ledger
            let result = try intent.perform()
            let value = result.value
            return .array((value ?? []).map(IncomesMCPOutput.item))
        }
    }

    static var getPreviousItemContent: Self {
        .init(
            "get_previous_item_content",
            GetPreviousItemContentIntent.title,
            [.date, .ledger],
            .read
        ) { input in
            let intent = GetPreviousItemContentIntent()
            intent.modelContainer = input.context.container
            intent.date = try input.date
            intent.ledger = try input.ledger
            let result = try intent.perform()
            let value: String? = result.value.flatMap(\.self)
            return value.map(MCP.Value.string) ?? .null
        }
    }

    static var getPreviousItemDate: Self {
        .init(
            "get_previous_item_date",
            GetPreviousItemDateIntent.title,
            [.date, .ledger],
            .read
        ) { input in
            let intent = GetPreviousItemDateIntent()
            intent.modelContainer = input.context.container
            intent.date = try input.date
            intent.ledger = try input.ledger
            let result = try intent.perform()
            let value: Date? = result.value.flatMap(\.self)
            return value.map(IncomesMCPOutput.date) ?? .null
        }
    }

    static var getPreviousItem: Self {
        .init(
            "get_previous_item",
            GetPreviousItemIntent.title,
            [.date, .ledger],
            .read
        ) { input in
            let intent = GetPreviousItemIntent()
            intent.modelContainer = input.context.container
            intent.date = try input.date
            intent.ledger = try input.ledger
            let result = try intent.perform()
            let value: ItemEntity? = result.value.flatMap(\.self)
            return value.map(IncomesMCPOutput.item) ?? .null
        }
    }

    static var getPreviousItemNetIncome: Self {
        .init(
            "get_previous_item_net_income",
            GetPreviousItemNetIncomeIntent.title,
            [.date, .ledger],
            .read
        ) { input in
            let intent = GetPreviousItemNetIncomeIntent()
            intent.modelContainer = input.context.container
            intent.date = try input.date
            intent.ledger = try input.ledger
            let result = try intent.perform()
            let value: IntentCurrencyAmount? = result.value.flatMap(\.self)
            return value.map(IncomesMCPOutput.amount) ?? .null
        }
    }

    static var getPreviousItems: Self {
        .init(
            "get_previous_items",
            GetPreviousItemsIntent.title,
            [.date, .ledger],
            .read
        ) { input in
            let intent = GetPreviousItemsIntent()
            intent.modelContainer = input.context.container
            intent.date = try input.date
            intent.ledger = try input.ledger
            let result = try intent.perform()
            let value = result.value
            return .array((value ?? []).map(IncomesMCPOutput.item))
        }
    }

    static var getRepeatItemsCount: Self {
        .init(
            "get_repeat_items_count",
            GetRepeatItemsCountIntent.title,
            [.repeatID, .ledger],
            .read
        ) { input in
            let intent = GetRepeatItemsCountIntent()
            intent.modelContainer = input.context.container
            intent.repeatID = try input.string(.repeatID)
            intent.ledger = try input.ledger
            let result = try intent.perform()
            let value = result.value
            return value.map(MCP.Value.int) ?? .null
        }
    }

    static var getYearItemsCount: Self {
        .init(
            "get_year_items_count",
            GetYearItemsCountIntent.title,
            [.date, .ledger],
            .read
        ) { input in
            let intent = GetYearItemsCountIntent()
            intent.modelContainer = input.context.container
            intent.date = try input.date
            intent.ledger = try input.ledger
            let result = try intent.perform()
            let value = result.value
            return value.map(MCP.Value.int) ?? .null
        }
    }
}
