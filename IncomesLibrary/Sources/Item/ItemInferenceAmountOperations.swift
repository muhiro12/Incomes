import Foundation

/// Reads a complete source number without passing through a generated floating-point value.
public enum ItemInferenceAmountOperations {
    private static let magnitudeUnits = "十百千万億兆"
    private static let maximumExpressionLength = 80

    /// Returns nil for an absent expression and requires one exact source-backed numeric value.
    @available(iOS 26.0, *)
    public static func amount(expression: String, sourceText: String, locale: Locale) throws -> Decimal? {
        let expression = expression.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !expression.isEmpty else {
            return nil
        }
        guard expression.count <= maximumExpressionLength else {
            throw ItemInferenceError.invalidResult
        }
        let numberExpression = numberExpression(expression, sourceText: sourceText, locale: locale)
        let candidates = [locale, Locale(identifier: "en_US_POSIX")].compactMap { locale in
            DecimalTextParser.parse(numberExpression, locale: locale)
        }
        guard candidates.contains(where: { $0 >= .zero }) else {
            throw ItemInferenceError.invalidResult
        }
        // The source owns decimal placement. A model sometimes drops every
        // separator; recover only a unique complete digit sequence, never a prefix.
        let source = sourceText.folding(options: .widthInsensitive, locale: locale)
        let monetarySource = excludingEarnedPointsRows(from: source)
        let matches = Set(sourceNumbers(monetarySource).compactMap { number -> Decimal? in
            guard let amount = DecimalTextParser.parse(number, locale: locale), amount >= .zero else {
                return nil
            }
            let preservesDigits = numberExpression.allSatisfy(\.isNumber) && !number.lowercased().contains("e")
                && digits(in: number) == digits(in: numberExpression)
            return candidates.contains(amount) || preservesDigits ? amount : nil
        })
        guard matches.count == 1, let amount = matches.first else {
            throw ItemInferenceError.invalidResult
        }
        return amount
    }
}

private extension ItemInferenceAmountOperations {
    static func excludingEarnedPointsRows(from source: String) -> String {
        // Only a standalone earned-points field is unambiguous. The same digits
        // on a payment line can still support an amount.
        let label = "(?:付与ポイント|獲得ポイント|(?:reward |loyalty )?points earned|earned points|"
            + "points gagnés|puntos ganados|获得积分)"
        let count = #"\+?\p{Nd}+(?:[.,'’\h]+\p{Nd}+)*"#
        let unit = #"(?:pts?\.?|ポイント|积分|points?|puntos?)?"#
        let pattern = #"(?im)^\h*"# + label + #"\h*:?\h*"# + count + #"\h*"# + unit + #"\h*$"#
        return source.replacingOccurrences(of: pattern, with: "", options: .regularExpression)
    }

    static func numberExpression(_ expression: String, sourceText: String, locale: Locale) -> String {
        let isCopied = sourceText.contains(expression)
        let expression = expression.folding(options: .widthInsensitive, locale: locale)
        let numbers = sourceNumbers(expression)
        guard isCopied, numbers.count == 1,
              let number = numbers.first, let range = expression.range(of: number) else {
            return expression
        }
        let currency = expression.replacingCharacters(in: range, with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let currencies = Locale.commonISOCurrencyCodes
            + ["$", "€", "£", "¥", "￥", "円", "元", locale.currencySymbol ?? ""]
        return currencies.contains(currency) ? number : expression
    }

    static func digits(in text: String) -> [Int] {
        text.compactMap(\.wholeNumberValue)
    }

    static func sourceNumbers(_ sourceText: String) -> [String] {
        let pattern = #"[+−-]?(?:[.,]\p{Nd}+|\p{Nd}+(?:[.,，．'’\u00A0\u202F\u2009 ]\p{Nd}+)*)(?:[eE][+-]?\p{Nd}+)?"#
        guard let regularExpression = try? NSRegularExpression(pattern: pattern) else {
            return []
        }
        return regularExpression.matches(
            in: sourceText,
            range: NSRange(sourceText.startIndex..., in: sourceText)
        )
        .compactMap { match in
            guard let range = Range(match.range, in: sourceText) else {
                return nil
            }
            // Either side may be a fragment of a scaled amount, as in 1万500円 or 3 万円.
            if followsMagnitude(sourceText[..<range.lowerBound]) || precedesMagnitude(sourceText[range.upperBound...]) {
                return nil
            }
            return String(sourceText[range])
        }
    }

    static func followsMagnitude(_ prefix: Substring) -> Bool {
        let preceding = prefix.reversed().drop { $0.isWhitespace && !$0.isNewline }
        guard let unit = preceding.first, magnitudeUnits.contains(unit) else {
            return false
        }
        // A separated trailing unit belongs to the number before it, not to a shop name ending in 十.
        if prefix.last?.isWhitespace == true {
            let previous = preceding.dropFirst().first
            return previous == nil || previous?.isNumber == true || previous?.isWhitespace == true
        }
        return true
    }

    static func precedesMagnitude(_ suffix: Substring) -> Bool {
        let remainder = suffix.drop(while: \.isWhitespace)
        guard let unit = remainder.first, magnitudeUnits.contains(unit) else {
            return false
        }
        guard suffix.first?.isWhitespace == true else {
            return true
        }
        // After a space, 万 in 万円 is a number word, whereas 千 in 千葉駅 is part of the place name.
        var isNumberWord = true
        let range = remainder.startIndex..<remainder.endIndex
        remainder.enumerateSubstrings(in: range, options: .byWords) { word, _, _, stop in
            isNumberWord = word?.allSatisfy(\.isNumber) ?? true
            stop = true
        }
        return isNumberWord
    }
}
