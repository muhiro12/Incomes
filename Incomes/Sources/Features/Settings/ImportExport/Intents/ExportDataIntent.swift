import AppIntents
import Foundation
import MHPlatform
import SwiftData

struct ExportDataIntent: AppIntent {
    static let title: LocalizedStringResource = .init("Export Incomes Data", table: "AppIntents")
    // Bulk financial-file disclosure is tracked with the existing authentication policy work.
    static let isDiscoverable = false

    @Dependency var modelContainer: ModelContainer

    @MainActor
    func perform() async throws -> some ReturnsValue<IntentFile> {
        try await perform { message in
            try await requestConfirmation(dialog: .init("\(message)"))
        }
    }

    @MainActor
    func perform(confirm: (String) async throws -> Void) async throws -> some ReturnsValue<IntentFile> {
        let context = modelContainer.mainContext
        let preparation = try IncomesIntentError.perform {
            try ItemExportOperations.prepareFile(context: context)
        }
        let ledgers = try IncomesIntentError.perform {
            try ItemExportOperations.fileLedgers(context: context)
        }
        let code = IncomesCurrencyPreference.fileCurrency().effectiveCode
        if let message = DataExportPriorityNotice.message(for: preparation) {
            try await confirm(message)
        }
        try Task.checkCancellation()
        let exportedAt = Date.now
        let data: Data
        do {
            data = try await Task.detached(priority: .userInitiated) {
                try ItemExportOperations.incomesFileData(
                    fileItems: preparation.items,
                    currencyCode: code,
                    exportedAt: exportedAt,
                    ledgers: ledgers
                )
            }.value
        } catch {
            throw IncomesIntentError(error)
        }
        try Task.checkCancellation()
        let stem = ItemExportOperations.filenameStem(exportedAt: exportedAt)
        return .result(value: IntentFile(
            data: data,
            filename: stem + "." + ItemExportOperations.fileExtension,
            type: .incomesData
        ))
    }
}
