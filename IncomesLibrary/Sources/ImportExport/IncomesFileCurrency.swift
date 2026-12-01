import Foundation

/// The app-wide currency selection and its meaning at the time of a file operation.
public struct IncomesFileCurrency: Equatable, Sendable {
    public enum Choice: Sendable {
        case undecided
        case keepCurrent
        case useFile
    }

    private static let currencyCodeLength = 3

    public let preference: String
    public let effectiveCode: String

    public init(preference: String, locale: Locale = .current) {
        self.preference = preference
        let code = preference.isEmpty ? locale.currency?.identifier : preference
        effectiveCode = Self.displayCode(code) ?? ""
    }

    /// Older files may contain arbitrary text. Only show three-letter currency codes as units.
    public static func displayCode(_ code: String?) -> String? {
        guard let code, code.utf8.count == currencyCodeLength,
              code.allSatisfy({ $0.isASCII && $0.isLetter && $0.isUppercase }) else {
            return nil
        }
        return code
    }

    /// A missing file code cannot establish that the units match.
    public func requiresConfirmation(fileCode: String?) -> Bool {
        effectiveCode.isEmpty || fileCode != effectiveCode
    }

    public func allowsImport(fileCode: String?, choice: Choice) -> Bool {
        guard requiresConfirmation(fileCode: fileCode) else {
            return true
        }
        switch choice {
        case .undecided:
            return false
        case .keepCurrent:
            return true
        case .useFile:
            return adoptionCode(fileCode: fileCode) != nil
        }
    }

    /// Only a different, explicitly selectable currency may replace the saved preference.
    public func adoptionCode(fileCode: String?) -> String? {
        guard let fileCode, fileCode != effectiveCode,
              let currency = CurrencyCode(rawValue: fileCode), currency != .system else {
            return nil
        }
        return fileCode
    }
}
