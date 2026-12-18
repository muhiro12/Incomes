import AppIntents
import Foundation
import MCP

extension IncomesMCPAction {
    static var exportData: Self {
        .init(
            "export_data",
            ExportDataIntent.title,
            [],
            .confirm
        ) { input in
            let intent = ExportDataIntent()
            intent.modelContainer = input.context.container
            let result = try await intent.perform(confirm: input.access.confirm)
            let value = result.value
            return value.map(IncomesMCPOutput.file) ?? .null
        }
    }

    static var importData: Self {
        .init(
            "import_data",
            ImportDataIntent.title,
            [.file, .policy, .recalculatesBalances, .adoptsFileCurrency],
            .confirm
        ) { input in
            let intent = ImportDataIntent()
            intent.modelContainer = input.context.container
            intent.notificationService = input.services.notificationService
            intent.logging = input.services.logging
            intent.file = try input.file
            intent.policy = try input.choice(.policy)
            intent.recalculatesBalances = try input.boolean(.recalculatesBalances)
            intent.adoptsFileCurrency = try input.boolean(.adoptsFileCurrency)
            let result = try await intent.perform(confirm: input.access.confirm)
            let value = result.value
            return value.map(MCP.Value.string) ?? .null
        }
    }

    static var previewDataImport: Self {
        .init(
            "preview_data_import",
            PreviewDataImportIntent.title,
            [.file, .policy],
            .read
        ) { input in
            let intent = PreviewDataImportIntent()
            intent.modelContainer = input.context.container
            intent.file = try input.file
            intent.policy = try input.choice(.policy)
            let result = try await intent.perform()
            let value = result.value
            return value.map(MCP.Value.string) ?? .null
        }
    }
}
