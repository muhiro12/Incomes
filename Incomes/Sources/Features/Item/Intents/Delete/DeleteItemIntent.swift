import AppIntents
import MHPlatform
import SwiftData

struct DeleteItemIntent: AppIntent {
    static let title: LocalizedStringResource = .init("Delete Item", table: "AppIntents")
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    @Parameter(title: "Item")
    var item: ItemEntity

    @Dependency var modelContainer: ModelContainer
    @Dependency var notificationService: NotificationService
    @Dependency var logging: MHLoggingBootstrap

    @MainActor
    func perform() async throws -> some IntentResult {
        try await perform {
            let details = try item.confirmationDetails(in: modelContainer.mainContext)
            try await requestConfirmation(dialog: "Delete this item? \(details)")
        }
    }

    @MainActor
    func perform(confirm: (() async throws -> Void)?) async throws -> some IntentResult {
        let context = modelContainer.mainContext
        let target = try item.reviewedItem(in: context)
        try await confirm?()
        try Task.checkCancellation()
        try await ItemDeleteCoordinator.delete(
            context: context,
            item: target.model,
            notificationService: notificationService,
            logger: intentLogger,
            reviewedItem: target.review
        )
        return .result()
    }
}

private extension DeleteItemIntent {
    @MainActor var intentLogger: MHLogger {
        IncomesIntentLoggingSupport.appIntentLogger(
            logging: logging,
            source: #fileID
        )
    }
}
