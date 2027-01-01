//
//  ItemInferenceService.swift
//  Incomes
//
//  Created by Codex on 2026/03/04.
//

import Foundation
import MHPlatform

@available(iOS 26.0, macOS 26.0, *)
enum ItemInferenceService {
    static func inferForm(
        text: String,
        locale: Locale,
        currentDate: Date,
        logger: MHLogger
    ) async throws -> ItemFormInferenceResult {
        let languageCode = ItemFormInferenceOperations.languageCode(for: locale)
        let metadata = IncomesLogging.metadata(
            ("language_code", languageCode),
            ("text_length", IncomesLogging.count(text.count))
        )
        logger.notice("inference.requested", metadata: metadata)
        do {
            let result = try await ItemFoundationModelInferenceOperations.inferForm(
                text: text,
                locale: locale,
                currentDate: currentDate
            )
            logger.notice("inference.completed", metadata: metadata)
            return result
        } catch {
            if error is CancellationError {
                throw error
            }

            let inferenceError = (error as? ItemInferenceError) ?? .generationFailed
            let failureMetadata = IncomesLogging.errorMetadata(inferenceError, context: metadata)
            logger.error(
                "inference.failed",
                metadata: failureMetadata
            )
            throw inferenceError
        }
    }
}
