import Foundation
@testable import IncomesLibrary
import SwiftData
import Testing

struct ScreenshotFixtureTests {
    @Test(
        arguments: ["en_US", "ja_JP"],
        ["2000-12-31T12:00:00Z", "2001-01-31T12:00:00Z"]
    )
    func screenshotFixture_survives_same_amount_collision_and_uses_reference_month(
        localeIdentifier: String,
        referenceDateString: String
    ) throws {
        let context = ModelContext(try ModelContainerFactory.inMemory())
        let referenceDate = shiftedDate(referenceDateString)
        let locale = Locale(identifier: localeIdentifier)
        let fixtures = try SampleDataOperations.seedScreenshotAndSave(
            context: context,
            referenceDate: referenceDate,
            locale: locale
        )
        let card = try #require(try fixtures.item(for: .cardPayment, context: context))
        let cardID = card.persistentModelID

        #expect(fixtures.referenceDate == referenceDate)
        #expect(fetchItems(context).count == 217)
        #expect(Calendar.current.isDate(card.localDate, equalTo: referenceDate, toGranularity: .month))
        #expect(Calendar.current.component(.day, from: card.localDate) == 7)
        #expect(card.outgo == LocaleAmountConverter.localizedAmount(baseUSD: 900, locale: locale))
        let cardTemplate = try #require(ItemSampleDataSeeder.creditTemplates().first { $0.fixtureKey == .cardPayment })
        #expect(card.content == cardTemplate.content)
        try verifyScreenshotNavigation(card: card, fixtures: fixtures, context: context)

        let decoy = try createItem(
            context: context,
            input: .init(
                date: referenceDate,
                content: "Same amount decoy",
                income: .zero,
                outgo: card.outgo,
                category: "Same amount",
                priority: 0
            )
        )
        try context.save()

        let reopenedContext = ModelContext(context.container)
        let monthlyItems = try ItemQueryOperations.items(context: reopenedContext, date: fixtures.referenceDate)
        #expect(monthlyItems.first { $0.outgo == card.outgo }?.persistentModelID == decoy.persistentModelID)
        let resolved = try #require(try fixtures.item(for: .cardPayment, context: reopenedContext))
        #expect(resolved.persistentModelID == cardID)
        #expect(resolved.persistentModelID != decoy.persistentModelID)
        try verifyScreenshotNavigation(card: resolved, fixtures: fixtures, context: reopenedContext)
    }

    @Test
    func screenshotFixture_rejects_existing_samples_without_changes() throws {
        let context = ModelContext(try ModelContainerFactory.inMemory())
        let referenceDate = shiftedDate("2001-01-01T12:00:00Z")
        try SampleDataOperations.seedAndSave(context: context, profile: .minimal, baseDate: referenceDate)
        let before = Set(fetchItems(context).map(\.persistentModelID))

        #expect(throws: ScreenshotFixtureError.nonEmptyStore) {
            try SampleDataOperations.seedScreenshotAndSave(context: context, referenceDate: referenceDate)
        }
        #expect(Set(fetchItems(context).map(\.persistentModelID)) == before)
        #expect(!context.hasChanges)
    }
}

private extension ScreenshotFixtureTests {
    func verifyScreenshotNavigation(
        card: Item,
        fixtures: SampleDataOperations.ScreenshotFixtures,
        context: ModelContext
    ) throws {
        let selection = try MainNavigationOperations.initialSelection(
            context: context,
            restoredRoute: nil,
            date: fixtures.referenceDate
        )
        let monthTag = try #require(card.tags?.first { $0.type == .yearMonth })
        #expect(selection.selectedTag?.persistentModelID == monthTag.persistentModelID)

        let outcome = try MainNavigationOperations.execute(
            route: .item(PersistentIdentifierCoder.encode(card.persistentModelID)),
            context: context
        )
        guard case let .itemDetail(itemID) = outcome else {
            Issue.record("Expected screenshot card-payment detail")
            return
        }
        #expect(itemID == card.persistentModelID)
    }
}
