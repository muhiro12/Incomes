import MHPlatform
import SwiftUI

@available(iOS 26.0, macOS 26.0, *)
struct MonthlySummarySection: View {
    struct CachedSummary {
        let input: MonthlySummaryGenerationInput
        let result: MonthlySummaryResult
    }

    private struct GenerationRequest: Equatable {
        let input: MonthlySummaryGenerationInput
        let id = UUID()
    }

    @Environment(MHLoggingBootstrap.self)
    private var logging
    @Environment(\.locale)
    private var locale

    @AppStorage(\.currencyCode, default: "")
    private var currencyCode

    @Binding private var cachedSummary: CachedSummary?
    @LedgerItemQuery private var previousItems: [Item]

    @State private var pendingRequest: GenerationRequest?
    @State private var errorMessage: String?

    private let currentItems: [Item]
    private let date: Date

    var body: some View {
        let request = pendingRequest
        let input = generationInput

        MonthlySummaryPopover(
            generatedSummary: cachedSummary?.input == input ? cachedSummary?.result : nil,
            isGenerating: request != nil,
            errorMessage: errorMessage
        ) {
            cachedSummary = nil
            errorMessage = nil
            pendingRequest = .init(input: generationInput)
        }
        .onChange(of: input) {
            pendingRequest = nil
            cachedSummary = nil
            errorMessage = nil
        }
        .task(id: request) {
            guard let request else {
                return
            }
            await generateSummary(for: request)
        }
    }

    init(
        date: Date,
        currentItems: [Item],
        ledgerIdentifier: LedgerIdentifier,
        cachedSummary: Binding<CachedSummary?>
    ) {
        self.date = date
        self.currentItems = currentItems
        _cachedSummary = cachedSummary
        _previousItems = .init(
            .items(
                .dateIsSameMonthAs(MonthlySummaryOperations.previousMonthDate(from: date)),
                ledgerIdentifier: ledgerIdentifier
            )
        )
    }
}

@available(iOS 26.0, macOS 26.0, *)
private extension MonthlySummarySection {
    var generationInput: MonthlySummaryGenerationInput {
        .init(
            currentItems: currentItems,
            previousItems: previousItems,
            currencyCode: currencyCode,
            localeIdentifier: locale.identifier
        )
    }

    private func generateSummary(for request: GenerationRequest) async {
        guard !Task.isCancelled, pendingRequest == request, generationInput == request.input else {
            return
        }

        do {
            let summary = try await MonthlySummaryGenerator.generate(
                currentItems: currentItems,
                previousItems: previousItems,
                date: date,
                currencyCode: currencyCode,
                locale: locale,
                logger: IncomesLogging.logger(
                    logging: logging,
                    category: IncomesLogging.Category.inference,
                    source: #fileID
                )
            )
            guard !Task.isCancelled, pendingRequest == request, generationInput == request.input else {
                return
            }
            cachedSummary = .init(input: request.input, result: summary)
        } catch {
            guard !Task.isCancelled, pendingRequest == request, generationInput == request.input else {
                return
            }
            errorMessage = ErrorMessageOperations.message(from: error)
        }
        pendingRequest = nil
    }
}
