import Foundation
import SwiftData

public extension SampleDataOperations {
    /// Semantic keys used only by generated fixtures, never by stored financial records.
    enum FixtureKey: Hashable, Sendable {
        case cardPayment
    }

    /// A capture-local mapping into the isolated store that supplied the fixtures.
    struct ScreenshotFixtures: Sendable {
        public let referenceDate: Date
        private let itemIDs: [FixtureKey: PersistentIdentifier]

        init(referenceDate: Date, itemIDs: [FixtureKey: PersistentIdentifier]) {
            self.referenceDate = referenceDate
            self.itemIDs = itemIDs
        }

        /// Resolves the fixture in its original capture store, using its saved identity.
        public func item(for key: FixtureKey, context: ModelContext) throws -> Item? {
            guard let itemID = itemIDs[key] else {
                return nil
            }
            return try ItemQueryOperations.item(context: context, persistentID: itemID)
        }
    }

    /// Seeds the canonical standard ledger in a fresh isolated capture store.
    /// The reference date selects the card-payment occurrence by template key
    /// and local month, independent of translated names or currency conversion.
    static func seedScreenshotAndSave(
        context: ModelContext,
        referenceDate: Date,
        locale: Locale = .current
    ) throws -> ScreenshotFixtures {
        let configurations = context.container.configurations
        guard configurations.count == 1,
              let configuration = configurations.first,
              configuration.isStoredInMemoryOnly,
              configuration.cloudKitContainerIdentifier == nil else {
            throw ScreenshotFixtureError.invalidStore
        }
        let cardPayment = try ItemMutationSupport.performAndSave(context: context) {
            guard try context.fetchCount(FetchDescriptor<Item>()) == .zero,
                  try context.fetchCount(FetchDescriptor<Tag>()) == .zero else {
                throw ScreenshotFixtureError.nonEmptyStore
            }
            let seeded = try ItemSampleDataSeeder.seedLedger(
                context: context,
                baseDate: referenceDate,
                locale: locale,
                monthOffsets: ItemSampleDataSeeder.standardMonthOffsets()
            )
            let matches = seeded.filter { entry in
                entry.fixtureKey == .cardPayment
                    && Calendar.current.isDate(entry.item.localDate, equalTo: referenceDate, toGranularity: .month)
            }
            guard matches.count == 1, let cardPayment = matches.first?.item else {
                throw ScreenshotFixtureError.missingCardPayment
            }
            return cardPayment
        }
        // SwiftData can assign the permanent identifier during save.
        return .init(referenceDate: referenceDate, itemIDs: [.cardPayment: cardPayment.persistentModelID])
    }
}

enum ScreenshotFixtureError: Error, Equatable, Sendable {
    case invalidStore
    case nonEmptyStore
    case missingCardPayment
}
