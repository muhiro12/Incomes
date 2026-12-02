//
//  IncomesCurrencyPreference.swift
//  Incomes
//
//  Created by Codex on 2026/06/10.
//

import Foundation
import MHPlatform

enum IncomesCurrencyPreference {
    static func fileCurrency() -> IncomesFileCurrency {
        .init(preference: preferredCurrencyCode())
    }

    static func preferredCurrencyCode() -> String {
        MHPreferenceStore().string(
            for: \.currencyCode,
            default: ""
        )
    }
}

extension IncomesFileCurrency {
    nonisolated func importNotice(fileCode: String?) -> String {
        let current = effectiveCode.isEmpty ? String(localized: "System") : effectiveCode
        if let fileCode = Self.displayCode(fileCode) {
            return String(localized: """
                File currency: \(fileCode). Current currency: \(current). Amounts are not converted. \
                Changing the app currency also changes how existing amounts are displayed.
                """)
        }
        return String(localized: "The file does not specify a currency. Import its amounts using \(current)?")
    }
}
