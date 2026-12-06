import Foundation

struct ReviewLedger: Decodable {
    static let yearMonthLength = 7

    let asOf: String
    let openingBalance: Int
    let rows: [ReviewEntry]

    var snapshots: [ReviewSnapshot] {
        var balance = openingBalance
        return rows.map { entry in
            balance += entry.amount
            return .init(entry: entry, balance: balance)
        }
    }

    var toDate: [ReviewSnapshot] {
        snapshots.filter { $0.entry.day <= asOf }
    }

    var monthEnds: [ReviewSnapshot] {
        let currentMonth = String(asOf.prefix(Self.yearMonthLength))
        let completed = toDate.filter { $0.entry.month < currentMonth }
        return Dictionary(grouping: completed, by: \.entry.month).values
            .compactMap(\.last).sorted { $0.entry.day < $1.entry.day }
    }

    var firstShortfall: ReviewSnapshot? {
        var previous = openingBalance
        for row in snapshots {
            if row.entry.day > asOf, previous >= 0, row.balance < 0 {
                return row
            }
            previous = row.balance
        }
        return nil
    }

    var months: [String] { Set(rows.map(\.month)).sorted() }

    var paymentNames: [String] { Set(rows.filter { $0.amount < 0 }.map(\.name)).sorted() }

    static func load() throws -> Self {
        guard let url = Bundle.main.url(forResource: "sample", withExtension: "json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        return try JSONDecoder().decode(Self.self, from: Data(contentsOf: url))
    }

    func expenses(month: String, name: String? = nil) -> [ReviewEntry] {
        rows.filter { $0.month == month && $0.amount < 0 && (name == nil || $0.name == name) }
    }

    func categoryAmounts(month: String) -> [String: Int] {
        Dictionary(grouping: expenses(month: month), by: \.category)
            .mapValues { rows in -rows.reduce(0) { $0 + $1.amount } }
    }
}

func yen(_ amount: Int) -> String {
    amount.formatted(.currency(code: "JPY").locale(Locale(identifier: "ja_JP")))
}
