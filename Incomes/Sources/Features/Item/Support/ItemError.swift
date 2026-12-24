//
//  ItemError.swift
//  Incomes
//
//  Created by Hiromu Nakano on 2025/06/12.
//

import Foundation

enum ItemError: @preconcurrency IncomesError {
    case entityConversionFailed
    case itemNotFound
    case noItemChanges
    case invalidRepeatMonthSelections

    var resource: LocalizedStringResource {
        switch self {
        case .entityConversionFailed:
            return .init(stringLiteral: "Failed to convert item entity")
        case .noItemChanges:
            return .init(stringLiteral: "Change at least one item field.")
        case .itemNotFound:
            return .init(stringLiteral: "Item not found")
        case .invalidRepeatMonthSelections:
            return .init(stringLiteral: "Repeat month selections are invalid")
        }
    }
}
