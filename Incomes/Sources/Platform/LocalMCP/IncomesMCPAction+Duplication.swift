import AppIntents
import Foundation
import MCP

extension IncomesMCPAction {
    static var applyYearlyDuplication: Self {
        .init(
            "apply_yearly_duplication",
            ApplyYearlyDuplicationIntent.title,
            [.sourceYear, .targetYear, .includeSingleItems, .minimumRepeatItemCount, .skipExistingItems, .ledger],
            .confirm
        ) { input in
            let intent = ApplyYearlyDuplicationIntent()
            intent.modelContainer = input.context.container
            intent.logging = input.services.logging
            intent.sourceYear = try input.integer(.sourceYear)
            intent.targetYear = try input.integer(.targetYear)
            intent.includeSingleItems = try input.boolean(.includeSingleItems)
            intent.minimumRepeatItemCount = try input.integer(.minimumRepeatItemCount)
            intent.skipExistingItems = try input.boolean(.skipExistingItems)
            intent.ledger = try input.ledger
            let result = try await intent.perform()
            let value = result.value
            return value.map(MCP.Value.int) ?? .null
        }
    }

    static var getYearlyDuplicationSourceYears: Self {
        .init(
            "get_yearly_duplication_source_years",
            GetYearlyDuplicationSourceYearsIntent.title,
            [.ledger],
            .read
        ) { input in
            let intent = GetYearlyDuplicationSourceYearsIntent()
            intent.modelContainer = input.context.container
            intent.ledger = try input.ledger
            let result = try intent.perform()
            let value = result.value
            return .array((value ?? []).map(MCP.Value.int))
        }
    }

    static var getYearlyDuplicationTargetYears: Self {
        .init(
            "get_yearly_duplication_target_years",
            GetYearlyDuplicationTargetYearsIntent.title,
            [.currentYear, .range],
            .read
        ) { input in
            let intent = GetYearlyDuplicationTargetYearsIntent()
            intent.currentYear = input.arguments["currentYear"]?.intValue
            intent.range = try input.integer(.range)
            let result = intent.perform()
            let value = result.value
            return .array((value ?? []).map(MCP.Value.int))
        }
    }

    static var previewYearlyDuplication: Self {
        .init(
            "preview_yearly_duplication",
            PreviewYearlyDuplicationIntent.title,
            [.sourceYear, .targetYear, .includeSingleItems, .minimumRepeatItemCount, .skipExistingItems, .ledger],
            .read
        ) { input in
            let intent = PreviewYearlyDuplicationIntent()
            intent.modelContainer = input.context.container
            intent.logging = input.services.logging
            intent.sourceYear = try input.integer(.sourceYear)
            intent.targetYear = try input.integer(.targetYear)
            intent.includeSingleItems = try input.boolean(.includeSingleItems)
            intent.minimumRepeatItemCount = try input.integer(.minimumRepeatItemCount)
            intent.skipExistingItems = try input.boolean(.skipExistingItems)
            intent.ledger = try input.ledger
            let result = try intent.perform()
            let value = result.value
            return value.map(MCP.Value.string) ?? .null
        }
    }

    static var suggestYearlyDuplication: Self {
        .init(
            "suggest_yearly_duplication",
            SuggestYearlyDuplicationIntent.title,
            [.minimumGroupCount, .includeSingleItems, .minimumRepeatItemCount, .skipExistingItems, .ledger],
            .read
        ) { input in
            let intent = SuggestYearlyDuplicationIntent()
            intent.modelContainer = input.context.container
            intent.minimumGroupCount = try input.integer(.minimumGroupCount)
            intent.includeSingleItems = try input.boolean(.includeSingleItems)
            intent.minimumRepeatItemCount = try input.integer(.minimumRepeatItemCount)
            intent.skipExistingItems = try input.boolean(.skipExistingItems)
            intent.ledger = try input.ledger
            let result = try intent.perform()
            let value: String? = result.value.flatMap(\.self)
            return value.map(MCP.Value.string) ?? .null
        }
    }
}
