import SwiftUI

struct ItemEditCoverageRows: View {
    @Environment(\.locale)
    private var locale
    let coverage: [ItemEditMonthCoverage]

    var body: some View {
        ForEach(coverage.indices, id: \.self) { index in
            switch coverage[index] {
            case .months(let range):
                Text(verbatim: monthText(range))
            case .occurrences(let records):
                if let first = records.first {
                    LabeledContent {
                        Text("\(records.count) Items")
                    } label: {
                        Text(verbatim: monthText(first.utcDate...first.utcDate))
                    }
                    ForEach(records, id: \.itemID) { record in
                        LabeledContent {
                            Text(record.content)
                        } label: {
                            Text(record.utcDate, format: Date.FormatStyle(timeZone: .gmt).year().month().day())
                        }
                    }
                }
            }
        }
    }

    private func monthText(_ range: ClosedRange<Date>) -> String {
        let formatter = DateIntervalFormatter()
        formatter.locale = locale
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = .gmt
        formatter.dateTemplate = "yMMM"
        return formatter.string(from: range.lowerBound, to: range.upperBound)
    }
}
