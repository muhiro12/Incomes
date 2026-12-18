import AppIntents
import MHPlatform
import SwiftData

struct ImportDataIntent: AppIntent {
    static let title: LocalizedStringResource = .init("Import Incomes Data", table: "AppIntents")
    // Public conflict review and locked-device behavior need their own product decision.
    static let isDiscoverable = false

    static var parameterSummary: some ParameterSummary {
        Summary {
            \.$file
            \.$policy
            \.$recalculatesBalances
            \.$adoptsFileCurrency
        }
    }

    @Parameter(title: "File", supportedContentTypes: [.json])
    var file: IntentFile
    @Parameter(title: "Import Policy", default: .merge)
    var policy: ImportDataPolicyIntentValue
    @Parameter(title: "Recalculate imported balances", default: false)
    var recalculatesBalances: Bool
    @Parameter(title: "Use Currency from File", default: false)
    var adoptsFileCurrency: Bool

    @Dependency var modelContainer: ModelContainer
    @Dependency var notificationService: NotificationService
    @Dependency var logging: MHLoggingBootstrap

    @MainActor
    func perform() async throws -> some ReturnsValue<String> {
        try await perform { message in
            try await requestConfirmation(dialog: .init("\(message)"))
        }
    }

    @MainActor
    func perform(confirm: (String) async throws -> Void) async throws -> some ReturnsValue<String> {
        let contents = try await DataImportIntentSupport.contents(of: file)
        let context = modelContainer.mainContext
        let currency = IncomesCurrencyPreference.fileCurrency()
        let difference = try IncomesIntentError.perform {
            try ItemImportOperations.difference(contents: contents, context: context)
        }
        let planned = ItemImportOperations.result(difference: difference, policy: policy.policy)
        guard planned.hasChanges else {
            return .result(value: String(localized: "Imported \(planned.addedCount) items."))
        }
        let summary = try confirmationSummary(contents: contents, difference: difference, currency: currency)
        try await confirm(summary)
        try Task.checkCancellation()
        let logger = IncomesIntentLoggingSupport.appIntentLogger(logging: logging, source: #fileID)
        do {
            let result = try await DataImportCoordinator.apply(
                .init(
                    contents: contents,
                    difference: difference,
                    policy: policy.policy,
                    balancePolicy: recalculatesBalances ? .recalculate : .preserveSavedBalances,
                    currency: currency,
                    currencyChoice: adoptsFileCurrency ? .useFile : .keepCurrent
                ),
                context: context,
                refreshNotificationSchedule: {
                    await IncomesMutationWorkflow.refreshNotificationSchedule(notificationService: notificationService)
                },
                logger: logger
            )
            return .result(value: String(localized: "Imported \(result.addedCount) items."))
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            throw IncomesIntentError(error)
        }
    }
}

private extension ImportDataIntent {
    @MainActor
    func confirmationSummary(
        contents: IncomesFileContents,
        difference: ItemImportDifference,
        currency: IncomesFileCurrency
    ) throws -> String {
        try IncomesIntentError.perform {
            let identifiers = ItemImportOperations.mutatedLedgerIdentifiers(
                difference: difference, policy: policy.policy
            )
            try LedgerMutationAccess.requireEditing(identifiers)
            let review = try ItemImportOperations.balanceReview(difference: difference, policy: policy.policy)
            if recalculatesBalances, !review.canRecalculate {
                throw ItemAmountError.balanceOutOfRange
            }
            var messages = [DataImportIntentSupport.summary(
                result: ItemImportOperations.result(difference: difference, policy: policy.policy),
                balanceReview: review,
                ledgerNameMatchNotice: difference.ledgerNameMatchNotice
            )]
            if recalculatesBalances {
                messages.append(String(localized: """
                    Recalculation starts at the earliest imported change in each ledger.
                    """))
            } else {
                messages.append(String(localized: "Saved balances are kept unless you choose recalculation."))
            }
            if let notice = try currencyNotice(contents: contents, currency: currency) {
                messages.append(notice)
            }
            return messages.joined(separator: "\n")
        }
    }

    func currencyNotice(contents: IncomesFileContents, currency: IncomesFileCurrency) throws -> String? {
        guard currency.requiresConfirmation(fileCode: contents.currencyCode) else {
            return nil
        }
        let notice = currency.importNotice(fileCode: contents.currencyCode)
        let choice: String
        if adoptsFileCurrency {
            guard let code = currency.adoptionCode(fileCode: contents.currencyCode) else {
                throw DataImportCoordinator.CurrencyChoiceError()
            }
            choice = String(localized: "Use \(code) for all ledgers")
        } else {
            choice = String(localized: "Keep the current currency")
        }
        return [notice, choice].joined(separator: "\n")
    }
}
