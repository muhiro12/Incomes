import Foundation
import SwiftData
import Testing

@testable import IncomesLibrary

@MainActor
struct ContentRenameTests {
    @Test
    func renameReopensWithScopedMembershipAndReorderedBalances() throws {
        let directory = try persistentTestDirectory(fileManager: .default)
        let url = directory.appendingPathComponent("rename.store")
        let container = try ModelContainerFactory.make(configuration: .init(url: url, cloudKitDatabase: .none))
        let context = ModelContext(container)
        let other = try LedgerOperations.create(context: context, name: "Other").id
        let series = UUID()
        func entry(_ name: String, _ amount: Decimal, owner: LedgerIdentifier = .default) throws -> Item {
            try Item.create(
                context: context,
                values: .init(
                    date: shiftedDate("2025-01-02T12:00:00Z"),
                    content: name,
                    income: amount,
                    outgo: 0,
                    category: "Group",
                    priority: 0,
                    ledgerIdentifier: owner
                ),
                repeatID: series
            )
        }
        let first = try entry("Alpha", 10)
        let second = try entry("Alpha", 20)
        _ = try entry("Middle", 40)
        let external = try entry("Alpha", 80, owner: other)
        let separateTag = Tag.createIgnoringDuplicates(context: context, name: "Alpha", type: .content)
        second.renameContent(to: separateTag)
        try context.save()
        try BalanceCalculator.calculate(in: context, for: [first, external])
        try context.save()
        let source = try #require(first.tags?.first { $0.type == .content })
        let sourceTags = try context.fetch(.tags(.nameIs("Alpha", type: .content)))
        let members = ContentRenameOperations.items(tags: sourceTags, named: "Alpha", ledgerIdentifier: .default)
        #expect(Set(members.map(\.id)) == [first.id, second.id])
        #expect(throws: ItemMutationError.targetsChanged) {
            try ContentRenameOperations.renameAndSave(
                context: context,
                review: .init(tag: source, items: [first], owner: .default),
                to: .init(context: context, named: "Zeta", owner: .default)
            )
        }
        let target = try ContentRenameOperations.renameAndSave(
            context: context,
            review: .init(tag: source, items: members, owner: .default),
            to: .init(context: context, named: "Zeta", owner: .default)
        )
        #expect(target.name == "Zeta")
        try checkReopenedStore(url: url, series: series, other: other)
    }

    private func checkReopenedStore(url: URL, series: UUID, other: LedgerIdentifier) throws {
        let reader = ModelContext(try ModelContainerFactory.readOnly(at: url))
        let stored = try reader.fetch(.items(.all, order: .forward))
        #expect(stored.map(\.content) == ["Middle", "Zeta", "Zeta"])
        #expect(stored[0].balance == 40)
        #expect(stored[1].balance == 40 + stored[1].income && stored[2].balance == 70)
        #expect(Set(stored.map(\.repeatID)) == [series])
        #expect(stored.allSatisfy { $0.category?.name == "Group" })
        let readTarget = try #require(try reader.fetch(.tags(.nameIs("Zeta", type: .content))).first)
        #expect(stored.suffix(2).allSatisfy { $0.tags?.contains(readTarget) == true })
        #expect(try reader.fetchCount(.tags(.nameIs("Alpha", type: .content))) == 1)
        let untouched = try #require(try reader.fetch(.items(.all, ledgerIdentifier: other)).first)
        #expect(untouched.content == "Alpha" && untouched.balance == 80)
    }
}

extension ContentRenameTests {
    @Test
    func independentReorderingsKeepTheirOwnClosingBalances() throws {
        let context = testContext
        let date = shiftedDate("2025-03-10T12:00:00Z")
        func make(_ name: String, priority: Int, balance: Decimal) throws -> Item {
            let item = try Item.create(
                context: context,
                values: .init(date: date, content: name, income: 10, outgo: 0, category: "Group", priority: priority),
                repeatID: UUID()
            )
            item.modify(balance: balance)
            return item
        }
        let early = try make("Alpha", priority: 2, balance: 20)
        let earlyPeer = try make("Middle", priority: 2, balance: 30)
        let between = try make("Keep", priority: 1, balance: 200)
        let late = try make("Alpha", priority: 0, balance: 500)
        let latePeer = try make("Middle", priority: 0, balance: 510)
        try context.save()
        let source = try #require(early.tags?.first { $0.type == .content })
        let members = ContentRenameOperations.items(tags: [source], named: "Alpha", ledgerIdentifier: .default)
        _ = try ContentRenameOperations.renameAndSave(
            context: context,
            review: .init(tag: source, items: members, owner: .default),
            to: .init(context: context, named: "Zeta", owner: .default)
        )
        #expect(earlyPeer.balance == 20 && early.balance == 30)
        #expect(between.balance == 200)
        #expect(latePeer.balance == 500 && late.balance == 510)
    }
}

extension ContentRenameTests {
    @Test
    func mergingRequiresTheReviewedDestinationInThisLedger() throws {
        let context = testContext
        let other = try LedgerOperations.create(context: context, name: "Other").id
        func entry(_ name: String, owner: LedgerIdentifier = .default) throws -> Item {
            try createItem(context: context, input: .init(
                date: shiftedDate("2025-03-10T12:00:00Z"),
                content: name,
                income: 10,
                outgo: 0,
                category: "Group",
                ledgerIdentifier: owner
            ))
        }
        let original = try entry("Source")
        _ = try entry("Target", owner: other)
        try context.save()
        let tag = try #require(original.tags?.first { $0.type == .content })
        let review = ContentRenameOperations.Review(tag: tag, items: [original], owner: .default)
        func destination() throws -> ContentRenameOperations.Destination {
            try .init(context: context, named: " Target ", owner: .default)
        }
        let beforeMerge = try destination()
        #expect(beforeMerge.itemCount == 0)
        let existing = try entry("Target")
        let duplicate = Tag.createIgnoringDuplicates(context: context, name: "Target", type: .content)
        try entry("Target").renameContent(to: duplicate)
        try context.save()
        #expect(throws: ItemMutationError.targetsChanged) {
            try ContentRenameOperations.renameAndSave(context: context, review: review, to: beforeMerge)
        }
        #expect(original.content == "Source")
        let reviewed = try destination()
        #expect(reviewed.itemCount == 2)
        _ = try ContentRenameOperations.renameAndSave(context: context, review: review, to: reviewed)
        #expect(try destination().itemCount == 3)
        #expect(existing.content == "Target" && original.content == "Target")
    }
}
