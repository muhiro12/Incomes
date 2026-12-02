import Foundation

/// Shared rules for validating and normalizing repeat month selections.
enum RepeatMonthSelectionRules {
    /// Returns the base selection derived from `baseDate`.
    static func baseSelection(
        baseDate: Date,
        calendar: Calendar = .current
    ) -> RepeatMonthSelection {
        .init(
            year: calendar.component(.year, from: baseDate),
            month: calendar.component(.month, from: baseDate)
        )
    }

    /// Returns the allowed years for repeating items.
    static func allowedYears(
        baseDate: Date,
        calendar: Calendar = .current
    ) -> [Int] {
        let year = calendar.component(.year, from: baseDate)
        return [year, year + 1]
    }

    /// Returns true when `selection` is valid for `baseDate`.
    static func isValid(
        _ selection: RepeatMonthSelection,
        baseDate: Date,
        calendar: Calendar = .current
    ) -> Bool {
        let isValidMonth = YearMonthComponentRules.isValidMonth(selection.month)
        let isValidYear = allowedYears(
            baseDate: baseDate,
            calendar: calendar
        ).contains(selection.year)
        return isValidMonth && isValidYear
    }

    /// Returns normalized selections with invalid values removed and base month included.
    static func normalized(
        _ selections: Set<RepeatMonthSelection>,
        baseDate: Date,
        calendar: Calendar = .current
    ) -> Set<RepeatMonthSelection> {
        var normalized = Set(
            selections.filter { selection in
                isValid(
                    selection,
                    baseDate: baseDate,
                    calendar: calendar
                )
            }
        )
        normalized.insert(
            baseSelection(
                baseDate: baseDate,
                calendar: calendar
            )
        )
        return normalized
    }

    /// Returns offsets for the additional items, in chronological order.
    static func additionalMonthOffsets(
        _ selections: Set<RepeatMonthSelection>,
        baseDate: Date,
        calendar: Calendar
    ) -> [Int] {
        let base = baseSelection(baseDate: baseDate, calendar: calendar)
        return normalized(selections, baseDate: baseDate, calendar: calendar)
            .subtracting([base])
            .map { selection in
                monthOffset(from: baseDate, to: selection, calendar: calendar)
            }
            .sorted()
    }

    /// Returns the month offset from `baseDate` to `selection`.
    static func monthOffset(
        from baseDate: Date,
        to selection: RepeatMonthSelection,
        calendar: Calendar = .current
    ) -> Int {
        let baseYear = calendar.component(.year, from: baseDate)
        let baseMonth = calendar.component(.month, from: baseDate)
        return (selection.year - baseYear) * YearMonthComponentRules.monthsPerYear
            + (selection.month - baseMonth)
    }
}
