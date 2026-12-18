import AppIntents
import Foundation
import MCP

@available(iOS 26.0, macOS 26.0, *)
extension IncomesMCPAction {
    static var inferItemForm: Self {
        .init(
            "infer_item_form",
            InferItemFormIntent.title,
            [.text],
            .read
        ) { input in
            let intent = InferItemFormIntent()
            intent.logging = input.services.logging
            intent.text = try input.string(.text)
            let result = try await intent.perform()
            let value = result.value
            return value.map(IncomesMCPOutput.form) ?? .null
        }
    }

    static var generateMonthlySummary: Self {
        .init(
            "generate_monthly_summary",
            GenerateMonthlySummaryIntent.title,
            [.date, .ledger],
            .read
        ) { input in
            let intent = GenerateMonthlySummaryIntent()
            intent.modelContainer = input.context.container
            intent.logging = input.services.logging
            intent.date = try input.date
            intent.ledger = try input.ledger
            let result = try await intent.perform()
            let value = result.value
            return value.map(MCP.Value.string) ?? .null
        }
    }

    static var searchItemsByNaturalLanguage: Self {
        .init(
            "search_items_by_natural_language",
            SearchItemsByNaturalLanguageIntent.title,
            [.request, .ledger],
            .read
        ) { input in
            let intent = SearchItemsByNaturalLanguageIntent()
            intent.modelContainer = input.context.container
            intent.request = try input.string(.request)
            intent.ledger = try input.ledger
            let result = try await intent.perform()
            let value = result.value
            return .array((value ?? []).map(IncomesMCPOutput.item))
        }
    }
}
