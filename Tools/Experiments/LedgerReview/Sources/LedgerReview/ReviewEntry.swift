import Foundation

struct ReviewEntry: Decodable, Identifiable {
    let day: String
    let name: String
    let category: String
    let amount: Int

    var id: String { day + name }
    var month: String { String(day.prefix(ReviewLedger.yearMonthLength)) }
}
