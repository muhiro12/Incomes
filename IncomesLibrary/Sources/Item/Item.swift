//
//  Item.swift
//  Incomes
//
//  Created by Hiromu Nakano on 2021/12/29.
//

import Foundation
import SwiftData

/// Current item model used by app and library clients.
public typealias Item = IncomesSchemaV2.Item

// @Model requires explicit public access on each model declaration.
// swiftlint:disable:next extension_access_modifier
extension IncomesSchemaV2 {
    /// A financial record representing one income/outgo entry with tags.
    @Model
    public final class Item {
        /// Keep this stored name to preserve the deployed CloudKit `CD_date` field.
        /// App clients read `utcDate` or `localDate`; predicates use this stored property.
        private(set) var date = Date(timeIntervalSinceReferenceDate: .zero)
        /// User-entered item description.
        public private(set) var content = ""
        /// Income amount assigned to the item.
        public private(set) var income = Decimal.zero
        /// Outgo amount assigned to the item.
        public private(set) var outgo = Decimal.zero
        /// Display priority used when multiple items share the same day.
        public private(set) var priority = 0
        /// Identifier shared by items in the same repeat series.
        public private(set) var repeatID = UUID()
        /// Running balance after applying this item.
        public private(set) var balance = Decimal.zero

        /// Derived tags currently attached to the item.
        /// SwiftData represents to-many relationships as optionals before faulting.
        @Relationship(inverse: \Tag.items)
        public private(set) var tags: [Tag]?  // swiftlint:disable:this discouraged_optional_collection

        private init() {
            // no-op
        }

        /// Creates a new item and attaches year/month/content/category tags.
        public static func create(
            context: ModelContext,
            values: ItemStoredValues,
            repeatID: UUID
        ) throws -> Item {
            try create(context: context, values: values, repeatID: repeatID, ledgerTag: nil)
        }

        /// Import supplies the actual destination Tag, including a newly inserted one.
        static func create(
            context: ModelContext,
            values: ItemStoredValues,
            repeatID: UUID,
            ledgerTag: Tag?
        ) throws -> Item {
            let ownershipTag = try ledgerTag ?? LedgerOperations.ownershipTag(
                values.ledgerIdentifier, context: context
            )
            let item = Item()
            context.insert(item)

            item.date = Calendar.utc.startOfDay(
                for: Calendar.utc.shiftedDate(
                    componentsFrom: values.date,
                    in: .current
                )
            )
            item.content = values.content
            item.income = values.income
            item.outgo = values.outgo
            item.priority = values.priority
            item.repeatID = repeatID

            item.tags = [
                try .create(
                    context: context,
                    name: values.date.stringValueWithoutLocale(.yyyy),
                    type: .year
                ),
                try .create(
                    context: context,
                    name: values.date.stringValueWithoutLocale(.yyyyMM),
                    type: .yearMonth
                ),
                try .create(
                    context: context,
                    name: values.content,
                    type: .content
                ),
                try .create(
                    context: context,
                    name: values.category,
                    type: .category
                )
            ]

            item.tags = (item.tags ?? []) + [ownershipTag]
            return item
        }

        /// Updates core fields and reattaches derived tags based on the new values.
        public func modify(
            values: ItemStoredValues,
            repeatID: UUID
        ) throws {
            self.date = Calendar.utc.startOfDay(
                for: Calendar.utc.shiftedDate(
                    componentsFrom: values.date,
                    in: .current
                )
            )
            self.content = values.content
            self.income = values.income
            self.outgo = values.outgo
            self.priority = values.priority
            self.repeatID = repeatID

            guard let context = modelContext else {
                return
            }

            let ownershipTags = (tags ?? []).filter { $0.type?.isLedgerOwnership == true }
            self.tags = [
                try .create(
                    context: context,
                    name: values.date.stringValueWithoutLocale(.yyyy),
                    type: .year
                ),
                try .create(
                    context: context,
                    name: values.date.stringValueWithoutLocale(.yyyyMM),
                    type: .yearMonth
                ),
                try .create(
                    context: context,
                    name: values.content,
                    type: .content
                ),
                try .create(
                    context: context,
                    name: values.category,
                    type: .category
                )
            ] + ownershipTags
        }

        /// Updates the stored description and its derived relationship together.
        func renameContent(to tag: Tag) {
            content = tag.name
            tags = (tags ?? []).filter { $0.type != .content } + [tag]
        }

        /// Updates the computed balance field.
        public func modify(balance: Decimal) {
            self.balance = balance
        }

        /// Replaces current tags with `tags`.
        public func modify(tags: [Tag]) {
            self.tags = tags
        }
    }
}

public extension Item {
    /// Missing ownership stays unassigned; it never implicitly becomes the standard book.
    var ledgerIdentifier: LedgerIdentifier {
        let metadata = (tags ?? []).filter { $0.type?.isLedgerOwnership == true }
        guard !metadata.isEmpty else {
            return .unassigned
        }
        let identifiers = metadata.compactMap(LedgerTagStorage.identifier(for:))
        guard identifiers.count == metadata.count, Set(identifiers).count == 1,
              let identifier = identifiers.first else {
            return .conflicting
        }
        return identifier
    }

    /// UTC date persisted in the store.
    var utcDate: Date {
        date
    }

    /// Local calendar date derived from `utcDate`.
    var localDate: Date {
        Calendar.current.shiftedDate(componentsFrom: utcDate, in: .utc)
    }

    /// `income - outgo`.
    var netIncome: Decimal {
        income - outgo
    }

    /// True when `netIncome > 0`.
    var isNetIncomePositive: Bool {
        netIncome > .zero
    }

    /// Year tag if present.
    var year: Tag? {
        tags?.first { tag in
            tag.type == .year
        }
    }

    /// Category tag if present.
    var category: Tag? {
        tags?.first { tag in
            tag.type == .category
        }
    }
}

extension Item: Comparable {
    public static func < (lhs: Item, rhs: Item) -> Bool {
        for descriptor in ItemOrdering.descriptors(order: .reverse) {
            let result = descriptor.compare(lhs, rhs)
            if result != .orderedSame {
                return result == .orderedAscending
            }
        }
        return false
    }
}

// MARK: - Test

public extension Item {
    /// Testing helper: creates an item without checking duplicate tags.
    static func createIgnoringDuplicates(
        context: ModelContext,
        values: ItemStoredValues,
        repeatID: UUID
    ) -> Item {
        let item = Item()
        context.insert(item)

        item.date = Calendar.utc.startOfDay(
            for: Calendar.utc.shiftedDate(
                componentsFrom: values.date,
                in: .current
            )
        )
        item.content = values.content
        item.income = values.income
        item.outgo = values.outgo
        item.priority = values.priority
        item.repeatID = repeatID

        item.tags = [
            .createIgnoringDuplicates(
                context: context,
                name: values.date.stringValueWithoutLocale(.yyyy),
                type: .year
            ),
            .createIgnoringDuplicates(
                context: context,
                name: values.date.stringValueWithoutLocale(.yyyyMM),
                type: .yearMonth
            ),
            .createIgnoringDuplicates(
                context: context,
                name: values.content,
                type: .content
            ),
            .createIgnoringDuplicates(
                context: context,
                name: values.category,
                type: .category
            )
        ]

        if let metadata = try? LedgerOperations.ownershipTag(values.ledgerIdentifier, context: context) {
            item.tags = (item.tags ?? []) + [metadata]
        }

        return item
    }
}
