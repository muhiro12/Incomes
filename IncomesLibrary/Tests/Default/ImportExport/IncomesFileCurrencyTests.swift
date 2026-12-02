import Foundation
@testable import IncomesLibrary
import Testing

struct IncomesFileCurrencyTests {
    @Test
    func system_exports_the_current_unit_and_preserves_the_selection_on_import() throws {
        let system = IncomesFileCurrency(preference: "", locale: .init(identifier: "en_GB"))
        let data = try ItemExportOperations.incomesFileData(fileItems: [], currencyCode: system.effectiveCode)
        let contents = try ItemImportOperations.read(data: data)
        #expect(contents.currencyCode == "GBP")
        #expect(!system.requiresConfirmation(fileCode: contents.currencyCode))
        #expect(system.adoptionCode(fileCode: contents.currencyCode) == nil)
        #expect(system.allowsImport(fileCode: "GBP", choice: .undecided))
        #expect(system != IncomesFileCurrency(preference: "GBP"))
        #expect(system != IncomesFileCurrency(preference: "", locale: .init(identifier: "ja_JP")))
    }

    @Test
    func only_different_selectable_codes_can_replace_the_preference() {
        let currency = IncomesFileCurrency(preference: "JPY", locale: .init(identifier: "en_US"))
        #expect(currency.effectiveCode == "JPY")
        #expect(currency.requiresConfirmation(fileCode: "USD"))
        #expect(currency.adoptionCode(fileCode: "USD") == "USD")
        #expect(!currency.allowsImport(fileCode: "USD", choice: .undecided))
        #expect(currency.allowsImport(fileCode: "USD", choice: .useFile))
        #expect(IncomesFileCurrency.displayCode("GBP") == "GBP")
        #expect(IncomesFileCurrency.displayCode("JPY\n") == nil)
        for code: String? in [nil, "", "GBP", "invalid"] {
            #expect(currency.requiresConfirmation(fileCode: code))
            #expect(currency.adoptionCode(fileCode: code) == nil)
            #expect(!currency.allowsImport(fileCode: code, choice: .useFile))
            #expect(!currency.allowsImport(fileCode: code, choice: .undecided))
            #expect(currency.allowsImport(fileCode: code, choice: .keepCurrent))
        }
    }
}
