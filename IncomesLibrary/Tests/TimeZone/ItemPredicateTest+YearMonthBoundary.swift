import Foundation
@testable import IncomesLibrary
import Testing

extension ItemPredicateTest {
    @Test(arguments: timeZones)
    func sameYearIncludesOnlyItemsInTheLocalYear(_ timeZone: TimeZone) throws {
        TimeZone.ReferenceType.default = timeZone
        try insertItem("Previous February", at: "2023-02-15T00:00:00Z")
        try insertItem("Previous year", at: "2023-12-31T23:59:59Z")
        try insertItem("Start", at: "2024-01-01T00:00:00Z")
        try insertItem("February", at: "2024-02-15T00:00:00Z")
        try insertItem("June", at: "2024-06-01T00:00:00Z")
        try insertItem("End", at: "2024-12-31T23:59:59Z")
        try insertItem("Next year", at: "2025-01-01T00:00:00Z")

        let expected = ["End", "February", "June", "Start"]
        let january = ItemPredicate.dateIsSameYearAs(shiftedDate("2024-01-01T00:00:00Z"))
        let february = ItemPredicate.dateIsSameYearAs(shiftedDate("2024-02-01T00:00:00Z"))
        #expect(try contents(matching: january).sorted() == expected)
        #expect(try contents(matching: february).sorted() == expected)
    }

    @Test(arguments: timeZones)
    func adjacentMonthsIncludeOnlyTheirOwnLocalDates(_ timeZone: TimeZone) throws {
        TimeZone.ReferenceType.default = timeZone
        try insertItem("January end", at: "2024-01-31T23:59:59Z")
        try insertItem("February start", at: "2024-02-01T00:00:00Z")
        try insertItem("February middle", at: "2024-02-14T12:00:00Z")
        try insertItem("Leap day", at: "2024-02-29T23:59:59Z")
        try insertItem("March start", at: "2024-03-01T00:00:00Z")
        try insertItem("March end", at: "2024-03-31T23:59:59Z")

        let january = ItemPredicate.dateIsSameMonthAs(shiftedDate("2024-01-01T00:00:00Z"))
        let february = ItemPredicate.dateIsSameMonthAs(shiftedDate("2024-02-01T00:00:00Z"))
        let march = ItemPredicate.dateIsSameMonthAs(shiftedDate("2024-03-01T00:00:00Z"))
        #expect(try contents(matching: january) == ["January end"])
        #expect(try contents(matching: february) == ["Leap day", "February middle", "February start"])
        #expect(try contents(matching: march) == ["March end", "March start"])
    }
}
