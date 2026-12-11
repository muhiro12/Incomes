import Foundation
@testable import IncomesLibrary
import Testing

struct ItemAmountColumnPresentationTests {
    @Test
    func item_amount_columns_hide_only_a_redundant_zero() {
        let incomeOnly = ItemSummaryOperations.itemAmountColumns(income: 100, outgo: .zero)
        #expect(incomeOnly.income == 100)
        #expect(incomeOnly.outgo == nil)

        let outgoOnly = ItemSummaryOperations.itemAmountColumns(income: .zero, outgo: 50)
        #expect(outgoOnly.income == nil)
        #expect(outgoOnly.outgo == 50)

        let bothZero = ItemSummaryOperations.itemAmountColumns(income: .zero, outgo: .zero)
        #expect(bothZero.income == .zero)
        #expect(bothZero.outgo == .zero)

        let bothNonzero = ItemSummaryOperations.itemAmountColumns(income: 100, outgo: 50)
        #expect(bothNonzero.income == 100)
        #expect(bothNonzero.outgo == 50)
    }

    @Test
    func item_amount_columns_preserve_small_nonzero_amounts() throws {
        let amount = try #require(Decimal(string: "0.0001", locale: Locale(identifier: "en_US_POSIX")))
        let both = ItemSummaryOperations.itemAmountColumns(income: amount, outgo: amount)

        #expect(both.income == amount)
        #expect(both.outgo == amount)

        let outgoOnly = ItemSummaryOperations.itemAmountColumns(income: .zero, outgo: amount)
        #expect(outgoOnly.income == nil)
        #expect(outgoOnly.outgo == amount)
    }
}
