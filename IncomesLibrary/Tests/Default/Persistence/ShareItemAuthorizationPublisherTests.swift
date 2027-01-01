#if os(iOS)
import Foundation
@testable import IncomesLibrary
import SwiftData
import Testing

@MainActor
struct ShareItemAuthorizationPublisherTests {
    @Test
    func overlappingEvidenceRefreshKeepsAuthorizationSuspendedUntilAllSucceed() throws {
        let fixture = try makeFixture()
        let publisher = fixture.publisher
        let first = try publisher.beginRefresh()
        let second = try publisher.beginRefresh()
        try publisher.endRefresh(second, succeeded: true)
        #expect(throws: ShareItemStoreAccess.Failure.notPrepared) {
            try fixture.access.extensionAuthorization(installation: "build1")
        }
        try publisher.endRefresh(first, succeeded: false)
        #expect(throws: ShareItemStoreAccess.Failure.notPrepared) {
            try fixture.access.extensionAuthorization(installation: "build1")
        }
        let recovery = try publisher.beginRefresh()
        try publisher.endRefresh(recovery, succeeded: true)
        let old = try fixture.access.extensionAuthorization(installation: "build1")
        #expect(!old.editingPolicy.isPremium)
        fixture.policy.isPremium = true
        let refresh = try publisher.beginRefresh()
        #expect(throws: ShareItemStoreAccess.Failure.notPrepared) {
            try fixture.access.extensionAuthorization(installation: "build1")
        }
        try publisher.endRefresh(refresh, succeeded: true)
        let new = try fixture.access.extensionAuthorization(installation: "build1")
        #expect(new.generation != old.generation)
        #expect(new.editingPolicy.isPremium)
    }

    @Test
    func disabledOwnerPreservesExistingPolicyAndPublishesEffectiveChanges() async throws {
        let fixture = try makeFixture()
        let operations = RemoteUpdateOperations()
        try operations.installShareAuthorizationPublisher(fixture.publisher) { Issue.record($0) }
        let initial = try fixture.access.extensionAuthorization(installation: "build1")
        #expect(!initial.editingPolicy.isPremium)
        var committedChanges = 0
        try await operations.performEditingPolicyChange {
            committedChanges += 1
            fixture.policy.isPremium = true
        }
        #expect(committedChanges == 1)
        let updated = try fixture.access.extensionAuthorization(installation: "build1")
        #expect(updated.generation != initial.generation)
        #expect(updated.editingPolicy.isPremium)
        var mutations = 0
        try await operations.performMutation { mutations += 1 }
        #expect(mutations == 1)
        #expect(operations.evaluatedDecision == nil)
    }

    @Test
    func policyChangeRefusesIndependentWriterAndRepublishesAfterRelease() throws {
        let fixture = try makeFixture()
        let publisher = fixture.publisher
        let token = try publisher.beginRefresh()
        try publisher.endRefresh(token, succeeded: true)
        let old = try fixture.access.extensionAuthorization(installation: "build1")
        _ = try fixture.access.withExclusiveAccess {
            #expect(throws: ShareItemStoreAccess.Failure.busy) {
                try publisher.performEditingPolicyChange(
                    onPublicationFailure: { Issue.record($0) },
                    { fixture.policy.isPremium = true }
                )
            }
        }
        #expect(!fixture.policy.isPremium)
        try publisher.performEditingPolicyChange(
            onPublicationFailure: { Issue.record($0) },
            { fixture.policy.isPremium = true }
        )
        let new = try fixture.access.extensionAuthorization(installation: "build1")
        #expect(new.generation != old.generation)
        #expect(new.editingPolicy.isPremium)
    }
}

private extension ShareItemAuthorizationPublisherTests {
    final class Policy {
        var isPremium = false
    }

    struct Fixture {
        let access: ShareItemStoreAccess
        let publisher: ShareItemAuthorizationPublisher
        let policy: Policy
    }

    func makeFixture() throws -> Fixture {
        let root = try persistentTestDirectory(fileManager: .default)
        let access = ShareItemStoreAccess(
            storeURL: Database.storeURL(in: root),
            coordinationURL: root.appendingPathComponent("coordination")
        )
        let container = try access.prepareAppStore {
            try ModelContainerFactory.make(configuration: .init(url: access.storeURL, cloudKitDatabase: .none))
        }
        let storage = SharedRemoteUpdateStorage(
            destination: root.appendingPathComponent("mirror"),
            source: root.appendingPathComponent("source"),
            appIdentifier: "test.incomes"
        )
        let policy = Policy()
        let publisher = ShareItemAuthorizationPublisher(
            access: access, storage: storage, installation: "build1", container: container
        ) {
            .init(isPremium: policy.isPremium, allowsUnverifiedEditing: false)
        }
        return .init(access: access, publisher: publisher, policy: policy)
    }
}
#endif
