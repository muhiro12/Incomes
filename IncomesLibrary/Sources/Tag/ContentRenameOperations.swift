import Foundation
import SwiftData

/// Renames the items reached through equivalent content tags within one ledger.
public enum ContentRenameOperations {
    /// Immutable source group and rows presented by the rename sheet.
    public struct Review: Identifiable {
        public let id: PersistentIdentifier
        public let source: String
        public let records: [ItemBalanceProjectionReview.RecordSignature]
        public let owner: LedgerIdentifier

        public init(tag: Tag, items: [Item], owner: LedgerIdentifier) {
            id = tag.persistentModelID
            source = tag.name
            records = items.map(ItemBalanceProjectionReview.RecordSignature.init)
            self.owner = owner
        }
    }

    /// The content group that will receive the renamed items in the selected ledger.
    public struct Destination: Equatable {
        public let name: String
        private let itemIDs: Set<PersistentIdentifier>

        public var itemCount: Int {
            itemIDs.count
        }

        public init(context: ModelContext, named name: String, owner: LedgerIdentifier) throws {
            self.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !self.name.isEmpty else {
                throw ItemFormInput.ValidationError.contentIsEmpty
            }
            let tags = try context.fetch(.tags(.nameIs(self.name, type: .content)))
            let members = ContentRenameOperations.items(tags: tags, named: self.name, ledgerIdentifier: owner)
            itemIDs = Set(members.map(\.persistentModelID))
        }
    }

    /// The same membership and financial order used by the list, preview and save.
    public static func items(tags: [Tag], named name: String, ledgerIdentifier: LedgerIdentifier) -> [Item] {
        let members = tags.filter { $0.type == .content && $0.name == name }
            .flatMap { TagQueryOperations.referencingItems(for: $0) }
            .filter { $0.ledgerIdentifier == ledgerIdentifier && $0.content == name }
        return Set(members).sorted(using: ItemOrdering.descriptors(order: .reverse))
    }

    /// Revalidates the displayed membership and saves the text, relationships and affected balances atomically.
    public static func renameAndSave(
        context: ModelContext,
        review: Review,
        to destination: Destination
    ) throws -> Tag {
        try ItemMutationSupport.performAndSave(context: context) {
            let name = destination.name
            let source = review.source
            let ledgerIdentifier = review.owner
            try LedgerOperations.requireAvailable(ledgerIdentifier, context: context)
            let sources = try context.fetch(.tags(.nameIs(source, type: .content)))
            let members = items(tags: sources, named: source, ledgerIdentifier: ledgerIdentifier)
            guard let tag = sources.first(where: { $0.id == review.id }), !members.isEmpty,
                  members.map(ItemBalanceProjectionReview.RecordSignature.init) == review.records else {
                throw ItemMutationError.targetsChanged
            }
            guard name != source else {
                return tag
            }
            guard try Destination(context: context, named: name, owner: ledgerIdentifier) == destination else {
                throw ItemMutationError.targetsChanged
            }
            let originalDays = try Set(members.map(\.localDate)).map { date in
                try context.fetch(.items(.dateIsSameDayAs(date), order: .forward, ledgerIdentifier: ledgerIdentifier))
            }
            let target = try Self.destination(context: context, tag: tag, name: name, records: review.records)
            for item in members {
                item.renameContent(to: target)
            }
            TagMutationOperations.deleteUnused(tags: sources)
            for day in originalDays {
                try updateReorderedBalances(day)
            }
            return target
        }
    }

    private static func destination(
        context: ModelContext,
        tag: Tag,
        name: String,
        records: [ItemBalanceProjectionReview.RecordSignature]
    ) throws -> Tag {
        if let existing = try TagQueryOperations.getByName(context: context, name: name, type: .content) {
            return existing
        }
        let ids = Set(records.map(\.itemID))
        if TagQueryOperations.referencingItems(for: tag).allSatisfy({ ids.contains($0.id) }) {
            tag.rename(storedName: name)
            return tag
        }
        return try Tag.create(context: context, name: name, type: .content)
    }

    /// A rename can reorder peers on one day. Anchor each changed interval at its saved closing balance
    /// so unrelated history, including imported balance adjustments, retains its original baseline.
    private static func updateReorderedBalances(_ original: [Item]) throws {
        let reordered = original.sorted(using: ItemOrdering.descriptors(order: .forward))
        let positions = Dictionary(uniqueKeysWithValues: original.enumerated().map { ($0.element.id, $0.offset) })
        var start = 0
        var furthest = 0
        for (index, item) in reordered.enumerated() {
            furthest = max(furthest, positions[item.id] ?? index)
            // Once both prefixes contain the same items, later moves cannot affect this interval.
            if furthest == index {
                if start < index {
                    try updateBalances(in: reordered[start...index], closingBalance: original[index].balance)
                }
                start = index + 1
            }
        }
    }

    private static func updateBalances(in items: ArraySlice<Item>, closingBalance: Decimal) throws {
        var balance = closingBalance
        for index in items.indices.reversed() {
            let item = items[index]
            item.modify(balance: balance)
            if index > items.startIndex {
                let net = try BalanceCalculator.netIncome(income: item.income, outgo: item.outgo)
                guard let previous = ExactAmountArithmetic.difference(balance, net),
                      AmountPrecision.isExactlyStorable(previous) else {
                    throw ItemAmountError.balanceOutOfRange
                }
                balance = previous
            }
        }
    }
}
