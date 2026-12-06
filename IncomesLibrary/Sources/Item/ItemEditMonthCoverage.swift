import Foundation

/// Compact calendar coverage of the stored occurrences selected for an edit.
public enum ItemEditMonthCoverage: Equatable, Sendable {
    /// A consecutive run of months with one occurrence each, expressed as UTC month starts.
    case months(ClosedRange<Date>)
    /// Exact selected occurrences in a month that contains multiple series members.
    case occurrences([ItemBalanceProjectionReview.RecordSignature])

    public static func coverage(
        records: [ItemBalanceProjectionReview.RecordSignature],
        seriesDates: [Date]
    ) -> [Self] {
        let calendar = Calendar.utc
        let series = Dictionary(grouping: seriesDates, by: calendar.startOfMonth(for:))
        let selected = Dictionary(grouping: records) { calendar.startOfMonth(for: $0.utcDate) }
        var result: [Self] = []
        for month in selected.keys.sorted() {
            if let members = selected[month], (series[month]?.count ?? members.count) > 1 {
                result.append(.occurrences(members.sorted { $0.utcDate < $1.utcDate }))
            } else if case .months(let previous) = result.last,
                      calendar.date(byAdding: .month, value: 1, to: previous.upperBound) == month {
                result[result.count - 1] = .months(previous.lowerBound...month)
            } else {
                result.append(.months(month...month))
            }
        }
        return result
    }
}

public extension ItemBalanceProjectionReview {
    /// A monthly overview is useful for multi-occurrence edit scopes.
    var showsRepeatMonths: Bool {
        scope == .futureItems || scope == .allItems
    }

    /// Date edits also show the span between the original and proposed dates.
    var movesEditedItem: Bool {
        guard case let .update(itemID, _) = target,
              let original = baseline.affectedRecords.first(where: { $0.itemID == itemID }) else {
            return false
        }
        let originalLocalDate = Calendar.current.shiftedDate(componentsFrom: original.utcDate, in: .utc)
        return !Calendar.current.isDate(originalLocalDate, inSameDayAs: draft.date)
    }

    /// Dates of the actual stored occurrences, including gaps in the selected series.
    var editMonthCoverage: [ItemEditMonthCoverage] {
        guard let series = baseline.affectedRecords.first?.repeatID else {
            return []
        }
        return ItemEditMonthCoverage.coverage(
            records: baseline.affectedRecords,
            seriesDates: baseline.records.filter { $0.repeatID == series }.map(\.utcDate)
        )
    }
}
