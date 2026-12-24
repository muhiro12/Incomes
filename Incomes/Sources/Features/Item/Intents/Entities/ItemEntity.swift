//
//  ItemEntity.swift
//  Incomes
//
//  Created by Hiromu Nakano on 2025/05/22.
//

import AppIntents
import SwiftData

struct ItemEntity: AppEntity {
    static let defaultQuery = ItemEntityQuery()

    static var typeDisplayRepresentation: TypeDisplayRepresentation {
        .init(
            name: .init("Item", table: "AppIntents"),
            numericFormat: LocalizedStringResource("\(placeholder: .int) Items", table: "AppIntents")
        )
    }

    var displayRepresentation: DisplayRepresentation {
        .init(
            title: .init("\(date.stringValue(.yyyyMMMd)) \(content)", table: "AppIntents"),
            subtitle: .init("Income: \(income.asCurrency), Outgo: \(outgo.asCurrency)", table: "AppIntents"),
            image: .init(
                systemName: netIncomeSystemName
            ),
            synonyms: [
                .init("\(content)", table: "AppIntents")
            ]
        )
    }

    let id: String
    let date: Date
    let content: String
    let income: Decimal
    let outgo: Decimal
    let netIncome: Decimal
    let category: String?
    let priority: Int
    let repeatID: UUID
    let ledgerIdentifier: LedgerIdentifier

    init?(_ model: Item) {
        guard let encodedID = try? PersistentIdentifierCoder.encode(model.id) else {
            return nil
        }
        id = encodedID
        date = model.localDate
        content = model.content
        income = model.income
        outgo = model.outgo
        netIncome = model.netIncome
        category = model.category?.name
        priority = model.priority
        repeatID = model.repeatID
        ledgerIdentifier = model.ledgerIdentifier
    }
}

extension ItemEntity {
    static func make(from model: Item) throws -> ItemEntity {
        guard let entity = ItemEntity(model) else {
            throw ItemError.entityConversionFailed
        }
        return entity
    }

    static func make(from model: Item?) throws -> ItemEntity? {
        try model.map { item in
            try make(from: item)
        }
    }

    static func make(from models: [Item]) throws -> [ItemEntity] {
        try models.map { item in
            try make(from: item)
        }
    }

    /// Identifies `model` for onscreen and notification context without
    /// building the whole entity.
    static func entityIdentifier(for model: Item) -> EntityIdentifier? {
        guard let encodedID = try? PersistentIdentifierCoder.encode(model.id) else {
            return nil
        }
        return .init(for: Self.self, identifier: encodedID)
    }

    /// Identifies the item behind an encoded persistent identifier, or returns
    /// `nil` when the string does not name an item.
    static func entityIdentifier(forEncodedID encodedID: String) -> EntityIdentifier? {
        guard (try? PersistentIdentifierCoder.decode(encodedID)) != nil else {
            return nil
        }
        return .init(for: Self.self, identifier: encodedID)
    }
}

extension ItemEntity {
    var netIncomeSystemName: String {
        // The filled circle is the entity-image variant of the shared symbol,
        // so Shortcuts shows the same direction shape as every other surface.
        "\(ItemSummaryOperations.netIncomePresentation(for: netIncome).symbolName).circle.fill"
    }

    func model(in context: ModelContext) throws -> Item {
        guard let model = try ItemQueryOperations.item(
            context: context,
            encodedIdentifier: id
        ) else {
            throw ItemError.itemNotFound
        }
        return model
    }
}

extension ItemEntity {
    @MainActor
    func reviewedItem(in context: ModelContext) throws -> (model: Item, review: ItemEditScopeReview) {
        let model = try model(in: context)
        guard model.ledgerIdentifier == ledgerIdentifier, model.repeatID == repeatID,
              model.localDate == date, model.content == content, model.income == income,
              model.outgo == outgo, model.category?.name == category, model.priority == priority else {
            throw ItemMutationError.targetsChanged
        }
        return (model, try ItemEditScopeReview(context: context, item: model, scope: .thisItem))
    }

    @MainActor
    func confirmationDetails(in context: ModelContext) throws -> String {
        guard let ledger = try LedgerIntentSupport.entities(context: context).first(where: { ledger in
            ledger.identifier == ledgerIdentifier
        }) else {
            throw LedgerError.invalidIdentifier
        }
        return "\(ledger.name) · \(date.stringValue(.yyyyMMMd)) · \(content) · \(netIncome.asCurrency)"
    }
}
