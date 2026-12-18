import AppIntents
import Foundation
import MCP

extension IncomesMCPAction {
    static var getYearlyDuplicationSourceYears: Self {
        .init(
            "get_yearly_duplication_source_years",
            GetYearlyDuplicationSourceYearsIntent.self,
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
            GetYearlyDuplicationTargetYearsIntent.self,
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

    static var suggestYearlyDuplication: Self {
        .init(
            "suggest_yearly_duplication",
            SuggestYearlyDuplicationIntent.self,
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
