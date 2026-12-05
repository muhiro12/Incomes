import Foundation
import SwiftData

/// The stored records shown for one scope immediately before an item edit.
public struct ItemEditScopeReview: Equatable, Sendable {
    public let itemID: PersistentIdentifier
    public let scope: ItemMutationScope
    public let records: [ItemBalanceProjectionReview.RecordSignature]

    public let coverage: [ItemEditMonthCoverage]

    /// Resolves the same ledger and repeat series used by the subsequent mutation.
    public init(context: ModelContext, item: Item, scope: ItemMutationScope) throws {
        guard item.modelContext === context, !item.isDeleted else {
            throw ItemMutationError.targetsChanged
        }
        self.itemID = item.persistentModelID
        self.scope = scope
        let items = try ItemMutationSupport.itemsForMutationScope(context: context, item: item, scope: scope)
        records = ItemBalanceProjectionReview.RecordSignature.sorted(from: items)
        let series = scope == .allItems ? items : try ItemMutationSupport.itemsForMutationScope(
            context: context, item: item, scope: .allItems
        )
        coverage = ItemEditMonthCoverage.coverage(records: records, seriesDates: series.map(\.utcDate))
    }
}

extension ItemBalanceProjectionReview.RecordSignature {
    static func sorted(
        from items: [Item]
    ) -> [Self] {
        items.map(Self.init)
            .sorted(using: ItemOrdering.descriptors(
                date: \.utcDate,
                priority: \.priority,
                content: \.content,
                identity: \.itemID
            ))
    }
}
