import Foundation
import FoundationModels
import IncomesLibrary

/// Shared platform-side inference used by the existing host form/Intent and
/// the Share Extension. The domain library stays independent of Foundation Models.
@available(iOS 26.0, macOS 26.0, *)
enum ItemFoundationModelInferenceOperations {
    static func inferForm(
        text: String,
        locale: Locale,
        currentDate: Date
    ) async throws -> ItemFormInferenceResult {
        do {
            let model = try FoundationModelAvailabilitySupport.defaultModel(
                for: locale,
                unavailableModelError: ItemInferenceError.unavailableModel,
                unsupportedLocaleError: ItemInferenceError.unsupportedLocale
            )
            let session = LanguageModelSession(model: model) {
                ItemFormInferenceOperations.instructions()
            }
            let prompt = ItemFormInferenceOperations.prompt(
                text: text,
                currentDate: currentDate,
                locale: locale
            )
            let response = try await session.respond(
                generating: ItemFormInferenceGeneratedFields.self,
                options: .init(samplingMode: .greedy)
            ) {
                prompt
            }
            return try validated(.init(
                generated: response.content, sourceText: text, referenceDate: currentDate, locale: locale
            ))
        } catch {
            if error is CancellationError {
                throw error
            }
            throw inferenceError(from: error)
        }
    }
}

@available(iOS 26.0, macOS 26.0, *)
private extension ItemFoundationModelInferenceOperations {
    static func validated(_ result: ItemFormInferenceResult) throws -> ItemFormInferenceResult {
        try ItemFormInferenceOperations.validate(
            dateString: result.date,
            content: result.content,
            income: result.income,
            outgo: result.outgo
        )
        if result.hasUnspecifiedAmount, result.income != .zero || result.outgo != .zero {
            throw ItemInferenceError.invalidResult
        }
        return result
    }

    static func inferenceError(from error: Error) -> ItemInferenceError {
        if let error = error as? ItemInferenceError {
            return error
        }

        if FoundationModelAvailabilitySupport.isUnsupportedLocaleError(error) {
            return .unsupportedLocale
        }

        return .generationFailed
    }
}
