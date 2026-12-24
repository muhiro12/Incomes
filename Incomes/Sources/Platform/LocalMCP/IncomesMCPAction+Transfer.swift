import AppIntents
import Foundation
import MCP

extension IncomesMCPAction {
    static var previewDataImport: Self {
        .init(
            "preview_data_import",
            PreviewDataImportIntent.self,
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
