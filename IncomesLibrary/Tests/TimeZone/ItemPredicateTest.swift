//
//  ItemPredicateTest.swift
//  Incomes
//
//  Created by Hiromu Nakano on 2025/04/25.
//

import Foundation
@testable import IncomesLibrary
import SwiftData
import Testing

@Suite(.serialized)
struct ItemPredicateTest {
    let context: ModelContext

    init() {
        context = testContext
    }

    func insertItem(_ content: String, at localDate: String) throws {
        try createItem(
            context: context,
            input: .init(date: shiftedDate(localDate), content: content, income: 1, outgo: 0, category: "Test")
        )
    }

    func contents(matching predicate: ItemPredicate) throws -> [String] {
        try context.fetch(.items(predicate)).map(\.content)
    }
}
