import AppIntents
import Foundation
import MHPlatform
import SwiftData

struct CreateScheduledItemIntent: AppIntent {
    static let title: LocalizedStringResource = .init("Create Scheduled Item", table: "AppIntents")
    static let isDiscoverable = false

    static var parameterSummary: some ParameterSummary {
        Summary {
            \.$date
            \.$content
            \.$income
            \.$outgo
            \.$category
            \.$priority
            \.$repeatMonths
            \.$ledger
        }
    }

    @Parameter(title: "Date", kind: .date)
    var date: Date
    @Parameter(title: "Content")
    var content: String
    @Parameter(title: "Income")
    var income: IntentCurrencyAmount
    @Parameter(title: "Outgo")
    var outgo: IntentCurrencyAmount
    @Parameter(title: "Category")
    var category: String
    @Parameter(title: "Priority", default: 0, inclusiveRange: (0, 10)) // swiftlint:disable:this no_magic_numbers
    var priority: Int
    @Parameter(title: "Repeat Months", default: "")
    var repeatMonths: String

    @Parameter(title: "Ledger")
    var ledger: LedgerEntity?

    @Dependency var modelContainer: ModelContainer
    @Dependency var notificationService: NotificationService
    @Dependency var logging: MHLoggingBootstrap

    @MainActor private var formInput: ItemFormInput {
        ItemIntentFormInputSupport.formInput(
            date: date,
            content: content,
            income: income,
            outgo: outgo,
            category: category,
            priority: priority,
            ledgerIdentifier: ledger?.identifier ?? .default
        )
    }

    @MainActor
    func perform() async throws -> some ReturnsValue<ItemEntity> {
        try ItemIntentFormInputSupport.validate(
            formInput: formInput,
            income: income,
            outgo: outgo,
            parameters: .init(
                content: $content,
                income: $income,
                outgo: $outgo,
                priority: $priority
            )
        )

        let item = try await ItemCreateCoordinator.create(
            context: modelContainer.mainContext,
            input: formInput,
            repeatMonthSelections: try ItemIntentFormInputSupport.repeatMonthSelections(
                from: repeatMonths
            ),
            dependencies: mutationDependencies
        )
        return .result(value: try ItemEntity.make(from: item))
    }
}

private extension CreateScheduledItemIntent {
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
