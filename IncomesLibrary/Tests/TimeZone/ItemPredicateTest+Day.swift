import Foundation
@testable import IncomesLibrary
import Testing

extension ItemPredicateTest {
    @Test(arguments: timeZones)
    func sameDayIncludesBothEndsOfTheLocalDay(_ timeZone: TimeZone) throws {
        TimeZone.ReferenceType.default = timeZone
        try insertItem("Previous morning", at: "2024-03-31T00:00:00Z")
        try insertItem("Previous evening", at: "2024-03-31T23:59:59Z")
        try insertItem("Start", at: "2024-04-01T00:00:00Z")
        try insertItem("End", at: "2024-04-01T23:59:59Z")
        try insertItem("Next day", at: "2024-04-02T00:00:00Z")

        let day = ItemPredicate.dateIsSameDayAs(shiftedDate("2024-04-01T00:00:00Z"))
        #expect(try contents(matching: day).sorted() == ["End", "Start"])
        let previousDay = ItemPredicate.dateIsSameDayAs(shiftedDate("2024-03-31T00:00:00Z"))
        #expect(try contents(matching: previousDay).sorted() == ["Previous evening", "Previous morning"])
    }

    @Test(arguments: timeZones)
    func localNewYearMatchesItsOwnDay(_ timeZone: TimeZone) throws {
        TimeZone.ReferenceType.default = timeZone
        try insertItem("New Year", at: "2024-01-01T00:00:00Z")

        let day = ItemPredicate.dateIsSameDayAs(shiftedDate("2024-01-01T00:00:00Z"))
        #expect(try contents(matching: day) == ["New Year"])
    }
}
