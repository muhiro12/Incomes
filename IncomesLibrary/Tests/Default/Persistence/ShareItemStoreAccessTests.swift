#if os(iOS)
import Foundation
@testable import IncomesLibrary
import SwiftData
import Testing

@MainActor
struct ShareItemStoreAccessTests {
    @Test
    func refusesMissingStoreAndUnpreparedBuild() throws {
        let access = try makeStoreAccess()
        #expect(throws: ShareItemStoreAccess.Failure.notPrepared) {
            _ = try access.extensionAuthorization(installation: "build1")
        }
        #expect(!FileManager.default.fileExists(atPath: access.storeURL.path))
        let container = try access.prepareAppStore {
            try makeContainer(at: access.storeURL)
        }
        #expect(throws: ShareItemStoreAccess.Failure.notPrepared) {
            _ = try access.extensionAuthorization(installation: "build1")
        }
        try access.markReady(
            installation: "build1", container: container, policyDigest: nil, editingPolicy: standardEditingPolicy
        )
        #expect(throws: ShareItemStoreAccess.Failure.notPrepared) {
            _ = try access.extensionAuthorization(installation: "build2")
        }
        let stale = try access.extensionAuthorization(installation: "build1")
        try access.markReady(
            installation: "build1", container: container, policyDigest: nil, editingPolicy: standardEditingPolicy
        )
        let authorization = try access.extensionAuthorization(installation: "build1")
        #expect(stale.generation != authorization.generation)
        #expect(throws: ShareItemStoreAccess.Failure.notPrepared) {
            try access.withExtensionWriter(installation: "build1", authorization: stale.generation) { _ in
                Issue.record("Stale update evaluation opened")
            }
        }
        #expect(throws: ShareItemStoreAccess.Failure.busy) {
            try access.withExclusiveAccess {
                try access.withExtensionWriter(installation: "build1", authorization: authorization.generation) { _ in
                    Issue.record("Overlapping writer acquired the lock")
                }
            }
        }
    }

    @Test
    func canonicalSavePreservesBookScopeAndRecalculatesSavedBalances() throws {
        let access = try makeStoreAccess()
        let container = try access.prepareAppStore {
            try makeContainer(at: access.storeURL)
        }
        let owner = container.mainContext
        let additional = try LedgerOperations.create(context: owner, name: "Other Book").id
        let baseDate = shiftedDate("2000-01-01T12:00:00Z")
        let laterDate = shiftedDate("2000-01-03T12:00:00Z")
        let insertedDate = shiftedDate("2000-01-02T12:00:00Z")
        for book in [LedgerIdentifier.default, additional] {
            _ = try ItemCreationOperations.createAndSaveWithOutcome(
                context: owner,
                input: input(date: baseDate, content: "Anchor", income: 100, ledger: book),
                repeatMonthSelections: []
            )
            _ = try ItemCreationOperations.createAndSaveWithOutcome(
                context: owner,
                input: input(date: laterDate, content: "Tail", income: 30, ledger: book),
                repeatMonthSelections: []
            )
        }
        try access.markReady(
            installation: "build1", container: container, policyDigest: nil, editingPolicy: standardEditingPolicy
        )
        let authorization = try access.extensionAuthorization(installation: "build1")
        let outcome = try access.withExtensionWriter(
            installation: "build1", authorization: authorization.generation
        ) { context in
            #expect(!context.autosaveEnabled)
            try LedgerAccessOperations.requireEditing([.default], isPremium: false)
            return try ItemCreationOperations.createAndSaveWithOutcome(
                context: context,
                input: input(date: insertedDate, content: "Shared receipt", income: 20, ledger: .default),
                repeatMonthSelections: []
            ).outcome
        }
        #expect(outcome.changedIDs.created.count == 1)
        #expect(outcome.followUpHints == ItemMutationSupport.followUpHints)
        let reopenedContainer = try makeContainer(at: access.storeURL)
        let reopened = reopenedContainer.mainContext
        let standardItems = try reopened.fetch(.items(.all, ledgerIdentifier: .default))
        let additionalItems = try reopened.fetch(.items(.all, ledgerIdentifier: additional))
        #expect(standardItems.count == 3)
        #expect(additionalItems.count == 2)
        #expect(standardItems.first { $0.content == "Tail" }?.balance == 150)
        #expect(additionalItems.first { $0.content == "Tail" }?.balance == 130)
    }

    @Test
    func appPreparationInvalidatesPriorGeneration() throws {
        let access = try makeStoreAccess()
        let container = try access.prepareAppStore {
            try makeContainer(at: access.storeURL)
        }
        try access.markReady(
            installation: "build1", container: container, policyDigest: nil, editingPolicy: standardEditingPolicy
        )
        let previous = try access.extensionAuthorization(installation: "build1")
        try access.prepareAppStore { () }
        #expect(throws: ShareItemStoreAccess.Failure.notPrepared) {
            try access.withExtensionWriter(installation: "build1", authorization: previous.generation) { _ in
                Issue.record("Invalidated marker opened")
            }
        }
    }

    @Test
    func hostMutationAfterSeparateWriterPreservesLatestSavedBalance() throws {
        let access = try makeStoreAccess()
        let container = try access.prepareAppStore {
            try makeContainer(at: access.storeURL)
        }
        let host = container.mainContext
        let baseDate = shiftedDate("2000-01-01T12:00:00Z")
        let middleDate = shiftedDate("2000-01-02T12:00:00Z")
        let tailDate = shiftedDate("2000-01-03T12:00:00Z")
        let appendedDate = shiftedDate("2000-01-04T12:00:00Z")
        for (date, name, value) in [(baseDate, "Anchor", Decimal(100)), (tailDate, "Tail", Decimal(30))] {
            _ = try ItemCreationOperations.createAndSaveWithOutcome(
                context: host,
                input: input(date: date, content: name, income: value, ledger: .default),
                repeatMonthSelections: []
            )
        }
        // Keep already-fetched models alive, as the visible host list may do.
        let retained = try host.fetch(.items(.all, ledgerIdentifier: .default))
        try access.markReady(
            installation: "build1", container: container, policyDigest: nil, editingPolicy: standardEditingPolicy
        )
        let authorization = try access.extensionAuthorization(installation: "build1")
        try access.withExtensionWriter(installation: "build1", authorization: authorization.generation) { context in
            _ = try ItemCreationOperations.createAndSaveWithOutcome(
                context: context,
                input: input(date: middleDate, content: "Shared", income: 20, ledger: .default),
                repeatMonthSelections: []
            )
        }
        try withExtendedLifetime(retained) {
            try access.withAppWriteAccess(context: host) {
                _ = try ItemCreationOperations.createAndSaveWithOutcome(
                    context: host,
                    input: input(date: appendedDate, content: "Host follow-up", income: 10, ledger: .default),
                    repeatMonthSelections: []
                )
            }
        }
        let reopened = try makeContainer(at: access.storeURL)
        #expect(try LedgerBalanceOperations.snapshot(context: reopened.mainContext).latestBalance == 160)
    }

    @Test
    func invalidDraftAndDeniedBookLeavePreparedStoreUnchanged() throws {
        let access = try makeStoreAccess()
        let container = try access.prepareAppStore {
            try makeContainer(at: access.storeURL)
        }
        let book = try LedgerOperations.create(context: container.mainContext, name: "Other Book").id
        try access.markReady(
            installation: "build1", container: container, policyDigest: nil, editingPolicy: standardEditingPolicy
        )
        let authorization = try access.extensionAuthorization(installation: "build1")
        #expect(throws: LedgerError.premiumRequired) {
            try access.withExtensionWriter(installation: "build1", authorization: authorization.generation) { _ in
                try LedgerAccessOperations.requireEditing([book], isPremium: false)
            }
        }
        #expect(throws: ItemFormInput.ValidationError.contentIsEmpty) {
            _ = try access.withExtensionWriter(
                installation: "build1", authorization: authorization.generation
            ) { context in
                try ItemCreationOperations.createAndSaveWithOutcome(
                    context: context,
                    input: input(date: .now, content: "", income: 100, ledger: .default),
                    repeatMonthSelections: []
                )
            }
        }
        let reopenedContainer = try makeContainer(at: access.storeURL)
        let reopened = reopenedContainer.mainContext
        #expect(try reopened.fetch(.allLedgerItems()).isEmpty)
    }
}

extension ShareItemStoreAccessTests {
    @Test
    func independentLockRefusesEveryCanonicalHostSaveBoundary() throws {
        let access = try makeStoreAccess()
        let container = try access.prepareAppStore {
            try makeContainer(at: access.storeURL)
        }
        let host = container.mainContext
        let ledger = try LedgerOperations.create(context: host, name: "Other Book").id
        let date = shiftedDate("2000-01-01T12:00:00Z")
        let originalInput = input(date: date, content: "Original", income: 100, ledger: .default)
        let record = try ItemCreationOperations.createAndSaveWithOutcome(
            context: host, input: originalInput, repeatMonthSelections: []
        ).value
        let tag = try #require(record.category)
        let contents = IncomesFileContents(
            formatVersion: 1, schemaVersion: "2.0.0", exportedAt: date, currencyCode: nil, items: []
        )
        let difference = try ItemImportOperations.difference(contents: contents, context: host)
        let before = try MutationStoreSnapshot(context: host)
        try access.withExclusiveAccess {
            try expectBookTagAndImportWritesRefused(
                host: host,
                ledger: ledger,
                tag: tag,
                contents: contents,
                difference: difference
            )
            #expect(throws: ShareItemStoreAccess.Failure.busy) {
                _ = try ItemCreationOperations.createAndSaveWithOutcome(
                    context: host, input: originalInput, repeatMonthSelections: []
                )
            }
            #expect(throws: ShareItemStoreAccess.Failure.busy) {
                _ = try ItemUpdateOperations.updateAndSaveWithOutcome(
                    context: host, item: record, input: originalInput, scope: .thisItem
                )
            }
            #expect(throws: ShareItemStoreAccess.Failure.busy) {
                _ = try ItemDeletionOperations.deleteAndSaveWithOutcome(context: host, item: record)
            }
            #expect(throws: ShareItemStoreAccess.Failure.busy) {
                _ = try TagMutationOperations.deleteAllOrphanTagsAndSave(context: host)
            }
            #expect(throws: ShareItemStoreAccess.Failure.busy) {
                try DataMaintenanceOperations.deleteAllDataAndSave(context: host)
            }
        }
        let reopened = try makeContainer(at: access.storeURL)
        #expect(try MutationStoreSnapshot(context: reopened.mainContext) == before)
        #expect(!host.hasChanges)
    }

    private func expectBookTagAndImportWritesRefused(
        host: ModelContext,
        ledger: LedgerIdentifier,
        tag: IncomesLibrary.Tag,
        contents: IncomesFileContents,
        difference: ItemImportDifference
    ) throws {
        #expect(throws: ShareItemStoreAccess.Failure.busy) {
            _ = try LedgerOperations.create(context: host, name: "Another")
        }
        #expect(throws: ShareItemStoreAccess.Failure.busy) {
            try LedgerOperations.rename(ledger, to: "Renamed", context: host)
        }
        #expect(throws: ShareItemStoreAccess.Failure.busy) {
            try LedgerOperations.rename(.default, to: "Standard Book", context: host)
        }
        #expect(throws: ShareItemStoreAccess.Failure.busy) {
            try LedgerOperations.resetDefaultName(context: host)
        }
        #expect(throws: ShareItemStoreAccess.Failure.busy) {
            _ = try TagRenameOperations.renameCategoryAndSave(context: host, tag: tag, to: "New Category")
        }
        #expect(throws: ShareItemStoreAccess.Failure.busy) {
            _ = try ItemImportOperations.applyAndSaveWithOutcome(
                contents: contents, reviewed: difference, policy: .replace, context: host
            )
        }
    }

    @Test
    func extensionOwnedContextCanSaveButIndependentHostContextCannotReuseItsLock() throws {
        let access = try makeStoreAccess()
        let container = try access.prepareAppStore {
            try makeContainer(at: access.storeURL)
        }
        let host = container.mainContext
        let draft = input(date: .now, content: "Shared", income: 20, ledger: .default)
        try access.markReady(
            installation: "build1", container: container, policyDigest: nil, editingPolicy: standardEditingPolicy
        )
        let authorization = try access.extensionAuthorization(installation: "build1")
        try access.withExtensionWriter(installation: "build1", authorization: authorization.generation) { context in
            #expect(throws: ShareItemStoreAccess.Failure.busy) {
                _ = try ItemCreationOperations.createAndSaveWithOutcome(
                    context: host, input: draft, repeatMonthSelections: []
                )
            }
            _ = try ItemCreationOperations.createAndSaveWithOutcome(
                context: context, input: draft, repeatMonthSelections: []
            )
        }
        let reopened = try makeContainer(at: access.storeURL)
        #expect(try reopened.mainContext.fetch(.allLedgerItems()).count == 1)
    }

    @Test
    func generationBindsExplicitBookAndOfflineEditingPolicy() throws {
        let access = try makeStoreAccess()
        let container = try access.prepareAppStore {
            try makeContainer(at: access.storeURL)
        }
        let book = try LedgerOperations.create(context: container.mainContext, name: "Other Book").id
        let storage = SharedRemoteUpdateStorage(
            destination: access.coordinationURL.appendingPathComponent("mirror"),
            source: access.coordinationURL.appendingPathComponent("app"),
            appIdentifier: "test.incomes"
        )
        let premium = ShareItemStoreAccess.EditingPolicy(isPremium: true, allowsUnverifiedEditing: true)
        try access.markReady(installation: "build1", container: container, policyDigest: nil, editingPolicy: premium)
        let old = try access.extensionAuthorization(installation: "build1")
        #expect(old.editingPolicy == premium)
        let ledgers = try access.extensionLedgers(installation: "build1", authorization: old.generation)
        #expect(Set(ledgers.map(\.id)) == [.default, book])
        try access.markReady(
            installation: "build1", container: container, policyDigest: nil, editingPolicy: standardEditingPolicy
        )
        let current = try access.extensionAuthorization(installation: "build1")
        #expect(current.editingPolicy == standardEditingPolicy)
        let additionalDraft = input(date: .now, content: "Additional", income: 100, ledger: book)
        #expect(throws: ShareItemStoreAccess.Failure.notPrepared) {
            _ = try ShareItemSaveOperations.commitVerifiedInput(
                input: additionalDraft, installation: "build1", access: access, authorization: old, storage: storage
            )
        }
        #expect(throws: LedgerError.premiumRequired) {
            _ = try ShareItemSaveOperations.commitVerifiedInput(
                input: additionalDraft, installation: "build1", access: access, authorization: current, storage: storage
            )
        }
        let standardDraft = input(date: .now, content: "Standard", income: 100, ledger: .default)
        let outcome = try ShareItemSaveOperations.commitVerifiedInput(
            input: standardDraft, installation: "build1", access: access, authorization: current, storage: storage
        )
        #expect(outcome.changedIDs.created.count == 1)
        let reopened = try makeContainer(at: access.storeURL)
        #expect(try reopened.mainContext.fetch(.items(.all, ledgerIdentifier: book)).isEmpty)
        #expect(try reopened.mainContext.fetch(.items(.all, ledgerIdentifier: .default)).count == 1)
    }

    @Test
    func mirrorsCurrentEvidenceWithoutChangingTheAppStore() throws {
        let root = try persistentTestDirectory(fileManager: .default)
        let app = root.appendingPathComponent("app")
        let shared = root.appendingPathComponent("shared")
        let storage = SharedRemoteUpdateStorage(destination: shared, source: app, appIdentifier: "test.incomes")
        let path = "test.incomes/1584472982/default/snapshot.json"
        let original = app.appendingPathComponent(path)
        let mirror = shared.appendingPathComponent(path)
        #expect(try storage.refreshMirror() == nil)
        try storage.validateMirror(digest: nil)
        try FileManager.default.createDirectory(
            at: original.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        try Data("synthetic-policy".utf8).write(to: original)
        let digest = try #require(try storage.refreshMirror())
        try storage.validateMirror(digest: digest)
        #expect(try Data(contentsOf: mirror) == Data(contentsOf: original))
        try Data("newer-policy".utf8).write(to: original)
        let newer = try #require(try storage.refreshMirror())
        #expect(digest != newer)
        #expect(throws: ShareItemStoreAccess.Failure.notPrepared) { try storage.validateMirror(digest: digest) }
        try FileManager.default.removeItem(at: mirror)
        #expect(throws: ShareItemStoreAccess.Failure.notPrepared) { try storage.validateMirror(digest: newer) }
        #expect(try Data(contentsOf: original) == Data("newer-policy".utf8))
        _ = try storage.refreshMirror()
        try FileManager.default.removeItem(at: original)
        #expect(try storage.refreshMirror() == nil)
        try storage.validateMirror(digest: nil)
    }
}

extension ShareItemStoreAccessTests {
    var standardEditingPolicy: ShareItemStoreAccess.EditingPolicy {
        .init(isPremium: false, allowsUnverifiedEditing: false)
    }

    func makeStoreAccess() throws -> ShareItemStoreAccess {
        let root = try persistentTestDirectory(fileManager: .default)
        return .init(
            storeURL: Database.storeURL(in: root),
            coordinationURL: root.appendingPathComponent("coordination")
        )
    }

    func makeContainer(at url: URL) throws -> ModelContainer {
        try ModelContainerFactory.make(configuration: .init(url: url, cloudKitDatabase: .none))
    }

    func input(date: Date, content: String, income: Decimal, ledger: LedgerIdentifier) -> ItemFormInput {
        .init(date: date, content: content, income: income, outgo: 0, category: "Shared", ledgerIdentifier: ledger)
    }
}
#endif
