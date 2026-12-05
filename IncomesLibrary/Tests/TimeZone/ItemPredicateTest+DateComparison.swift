import Foundation
@testable import IncomesLibrary
import Testing

extension ItemPredicateTest {
    @Test(arguments: timeZones)
    func beforeExcludesTheCutoffAndAfterIncludesIt(_ timeZone: TimeZone) throws {
        TimeZone.ReferenceType.default = timeZone
        try insertItem("Earlier", at: "2024-04-01T00:00:00Z")
        try insertItem("Previous day", at: "2024-04-30T23:59:59Z")
        try insertItem("Cutoff", at: "2024-05-01T00:00:00Z")
        try insertItem("Same day", at: "2024-05-01T00:00:01Z")
        try insertItem("Next day", at: "2024-05-02T00:00:00Z")
        try insertItem("Following month", at: "2024-06-01T00:00:00Z")

        let cutoff = shiftedDate("2024-05-01T00:00:00Z")
        #expect(try contents(matching: .dateIsBefore(cutoff)).sorted() == ["Earlier", "Previous day"])
        let onOrAfter = try contents(matching: .dateIsAfter(cutoff))
        #expect(onOrAfter.sorted() == ["Cutoff", "Following month", "Next day", "Same day"])
    }
}
