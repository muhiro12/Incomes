import Foundation
import UniformTypeIdentifiers

/// Accept only one ordinary text representation, as the containing Share sheet does.
enum ShareItemTextInput {
    enum Failure: LocalizedError {
        case invalidText, tooLong

        var errorDescription: String? {
            switch self {
            case .invalidText:
                String(localized: "Share a single selection of text.")
            case .tooLong:
                String(localized: "This text is too long. Keep only the transaction details and try again.")
            }
        }
    }

    private static let maximumInputBytes = 262_144

    static func receive(provider: NSItemProvider?, attributedText: String?) async throws -> String {
        guard let provider else {
            return try validated(attributedText)
        }
        guard !provider.hasItemConformingToTypeIdentifier(UTType.url.identifier),
              !provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier),
              !provider.hasItemConformingToTypeIdentifier(UTType.image.identifier) else {
            throw Failure.invalidText
        }
        let identifier: String
        if provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) {
            identifier = UTType.plainText.identifier
        } else if provider.hasItemConformingToTypeIdentifier(UTType.text.identifier) {
            identifier = UTType.text.identifier
        } else {
            throw Failure.invalidText
        }
        let value = try await provider.loadItem(forTypeIdentifier: identifier, options: nil)
        return try validated(value as? String ?? (value as? Data).flatMap { String(data: $0, encoding: .utf8) })
    }

    static func validated(_ text: String?) throws -> String {
        guard let text, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw Failure.invalidText
        }
        guard text.utf8.count <= maximumInputBytes else {
            throw Failure.tooLong
        }
        return text
    }
}
