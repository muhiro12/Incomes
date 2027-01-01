#if os(iOS)
import Foundation
@testable import IncomesLibrary
import MHPlatformCore
import SwiftData
import Testing

extension RemoteUpdateOperationsTests {
    @Test
    func configuredOwnerPublishesRetainedEvidenceAndInvalidatesOnDeniedMutation() async throws {
        let root = try persistentTestDirectory(fileManager: .default)
        let source = root.appendingPathComponent("source")
        let policyURL = source.appendingPathComponent("test.incomes/1584472982/default/snapshot.json")
        let fixture = try makeFixture(
            requirementOffset: .zero, store: .init(fileURL: policyURL)
        )
        let storage = SharedRemoteUpdateStorage(
            destination: root.appendingPathComponent("mirror"), source: source, appIdentifier: "test.incomes"
        )
        let access = ShareItemStoreAccess(
            storeURL: Database.storeURL(in: root),
            coordinationURL: root.appendingPathComponent("coordination")
        )
        let container = try access.prepareAppStore {
            try ModelContainerFactory.make(configuration: .init(url: access.storeURL, cloudKitDatabase: .none))
        }
        let publisher = ShareItemAuthorizationPublisher(
            access: access, storage: storage, installation: "build1", container: container
        ) {
            .init(isPremium: false, allowsUnverifiedEditing: false)
        }
        try fixture.operations.installShareAuthorizationPublisher(publisher) { Issue.record($0) }
        try await fixture.operations.prepare()
        let authorization = try access.extensionAuthorization(installation: "build1")
        #expect(authorization.policyDigest != nil)
        try storage.validateMirror(digest: authorization.policyDigest)
        await #expect(throws: RemoteUpdateError.updateRequired) {
            try await fixture.operations.checkMutationAllowed()
        }
        #expect(throws: ShareItemStoreAccess.Failure.notPrepared) {
            try access.extensionAuthorization(installation: "build1")
        }
    }

    @Test(arguments: [false, true])
    func shareRequiresRetainedPolicyUnlessExplicitlyAllowedOffline(allowsUnverifiedEditing: Bool) async throws {
        let fixture = try makeFixture()
        if allowsUnverifiedEditing {
            try await ShareItemSaveOperations.checkRetainedPolicy(
                controller: fixture.controller, allowsUnverifiedEditing: true
            )
        } else {
            await #expect(throws: RemoteUpdateError.policyUnavailable) {
                try await ShareItemSaveOperations.checkRetainedPolicy(
                    controller: fixture.controller, allowsUnverifiedEditing: false
                )
            }
        }
        #expect(await fixture.provider.fetchCount == 0)
    }

    @Test(arguments: [false, true])
    func shareNeverBypassesKnownRequiredUpdate(allowsUnverifiedEditing: Bool) async throws {
        let directory = try persistentTestDirectory(fileManager: .default)
        let store = MHRemoteUpdateStore(fileURL: directory.appendingPathComponent("snapshot.json"))
        let owner = try makeFixture(requirementOffset: .zero, store: store)
        try await owner.operations.prepare()
        let retained = try makeFixture(requirementOffset: .zero, store: store)
        await #expect(throws: RemoteUpdateError.updateRequired) {
            try await ShareItemSaveOperations.checkRetainedPolicy(
                controller: retained.controller, allowsUnverifiedEditing: allowsUnverifiedEditing
            )
        }
        #expect(await retained.provider.fetchCount == 0)
    }

    @Test
    func shareRefusesCorruptEvidenceEvenWithOfflineException() async throws {
        let directory = try persistentTestDirectory(fileManager: .default)
        let file = directory.appendingPathComponent("snapshot.json")
        let store = MHRemoteUpdateStore(fileURL: file)
        try Data("corrupt evidence".utf8).write(to: file)
        let fixture = try makeFixture(store: store)
        await #expect(throws: RemoteUpdateError.policyUnavailable) {
            try await ShareItemSaveOperations.checkRetainedPolicy(
                controller: fixture.controller, allowsUnverifiedEditing: true
            )
        }
        #expect(await fixture.provider.fetchCount == 0)
        #expect(try Data(contentsOf: file) == Data("corrupt evidence".utf8))
    }
}
#endif
