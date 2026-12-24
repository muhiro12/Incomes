import AppIntents
import Foundation
import MHPlatform
import SwiftData

struct UpdateItemIntent: AppIntent {
    static let title: LocalizedStringResource = .init("Update Item", table: "AppIntents")
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    @Parameter(title: "Item")
    var item: ItemEntity
    @Parameter(title: "Date", kind: .date)
    var date: Date?
    @Parameter(title: "Content")
    var content: String?
    @Parameter(title: "Income")
    var income: IntentCurrencyAmount?
    @Parameter(title: "Outgo")
    var outgo: IntentCurrencyAmount?
    @Parameter(title: "Category")
    var category: String?
    @Parameter(title: "Priority", inclusiveRange: (0, 10)) // swiftlint:disable:this no_magic_numbers
    var priority: Int?

    @Dependency var modelContainer: ModelContainer
    @Dependency var notificationService: NotificationService
    @Dependency var logging: MHLoggingBootstrap

    @MainActor
    func perform() async throws -> some ReturnsValue<ItemEntity> {
        try await perform {
            let details = try item.confirmationDetails(in: modelContainer.mainContext)
            try await requestConfirmation(
                dialog: "Update only this item? It will leave any repeating series. \(details)"
            )
        }
    }

    @MainActor
    func perform(confirm: (() async throws -> Void)?) async throws -> some ReturnsValue<ItemEntity> {
        let context = modelContainer.mainContext
        let target = try item.reviewedItem(in: context)
        let input = try updatedInput(for: target.model)
        try await confirm?()
        try Task.checkCancellation()
        try validateCurrency()
        let saved = try await ItemFormSaveCoordinator.save(
            scope: .thisItem,
            context: context,
            item: target.model,
            formInputData: input,
            dependencies: mutationDependencies,
            reviewedScope: target.review
        )
        guard let saved else {
            throw ItemError.entityConversionFailed
        }
        return .result(value: saved)
    }

    @MainActor
    private func updatedInput(for model: Item) throws -> ItemFormInput {
        try validateCurrency()
        let input = ItemFormInput(
            editing: model,
            date: date,
            content: content,
            income: income?.amount,
            outgo: outgo?.amount,
            category: category,
            priority: priority
        )
        try input.validate()
        guard !Calendar.current.isDate(input.date, inSameDayAs: item.date)
                || input.content != item.content || input.income != item.income || input.outgo != item.outgo
                || input.storedCategory != (item.category ?? "") || input.priority != item.priority else {
            throw ItemError.noItemChanges
        }
        return input
    }

    @MainActor
    private func validateCurrency() throws {
        let code = IncomesCurrencyPreference.preferredCurrencyCode()
        if let income, income.currencyCode != code {
            throw $income.needsValueError()
        }
        if let outgo, outgo.currencyCode != code {
            throw $outgo.needsValueError()
        }
    }
}

private extension UpdateItemIntent {
    @MainActor var intentLogger: MHLogger {
        IncomesIntentLoggingSupport.appIntentLogger(
            logging: logging,
            source: #fileID
        )
    }

    @MainActor var reviewLogger: MHLogger {
        IncomesIntentLoggingSupport.reviewFlowLogger(
            logging: logging,
            source: #fileID
        )
    }

    @MainActor var mutationDependencies: ItemMutationWorkflowDependencies {
        .init(
            notificationService: notificationService,
            logger: intentLogger,
            reviewLogger: reviewLogger
        )
    }
}
