import AppIntents
import Foundation
import MHPlatform

@available(iOS 26.0, macOS 26.0, *)
struct InferItemFormIntent: AppIntent {
    static let title: LocalizedStringResource = .init("Infer Item Form", table: "AppIntents")
    static let isDiscoverable = false

    @Parameter(title: "Text")
    var text: String
    @Dependency var logging: MHLoggingBootstrap

    @MainActor
    func perform() async throws -> some ReturnsValue<ItemFormInference> {
        let result = try await ItemInferenceService.inferForm(
            text: text,
            locale: .current,
            currentDate: Date(),
            logger: intentLogger
        )
        return .result(value: .init(result: result))
    }
}

@available(iOS 26.0, macOS 26.0, *)
private extension InferItemFormIntent {
    @MainActor var intentLogger: MHLogger {
        IncomesIntentLoggingSupport.appIntentLogger(
            logging: logging,
            source: #fileID
        )
    }
}
