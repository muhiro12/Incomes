#if os(iOS)
import Foundation
import MHPlatformCore

/// Creates an explicitly reviewed single Item from the Share Extension. The
/// containing app prepares the store and the generation-bound editing policy.
@preconcurrency
@MainActor
public enum ShareItemSaveOperations {
    /// A review session binds explicit destination choices to the generation
    /// observed before editing. A changed generation never silently authorizes
    /// saving a previously reviewed draft.
    public struct Session {
        /// Explicitly available editable ledger choices for this review.
        public let ledgers: [LedgerRecord]
        let installation: String
        let access: ShareItemStoreAccess
        let authorization: ShareItemStoreAccess.Authorization
        let storage: SharedRemoteUpdateStorage
    }

    /// Loads available editable destinations without selecting one implicitly.
    public static func session() throws -> Session {
        let appURL = Bundle.main.bundleURL.deletingLastPathComponent().deletingLastPathComponent()
        guard appURL.pathExtension == "app", let appBundle = Bundle(url: appURL),
              let appIdentifier = appBundle.bundleIdentifier,
              Bundle.main.bundleIdentifier == appIdentifier + ".ShareExtension" else {
            throw ShareItemStoreAccess.Failure.unavailable
        }
        let installation = try ShareItemStoreAccess.installationIdentity(bundle: appBundle)
        let access = try ShareItemStoreAccess.production()
        let authorization = try access.extensionAuthorization(installation: installation)
        let storage = try SharedRemoteUpdateStorage.production(appBundle: appBundle)
        try storage.validateMirror(digest: authorization.policyDigest)
        let books = try access.extensionLedgers(installation: installation, authorization: authorization.generation)
        return .init(
            ledgers: books.filter { book in
                book.isAvailable && LedgerAccessOperations.canEdit(
                    book.id, isPremium: authorization.editingPolicy.isPremium
                )
            },
            installation: installation,
            access: access,
            authorization: authorization,
            storage: storage
        )
    }

    /// The delivery surface is responsible for the explicit Create gesture,
    /// retry state, and post-commit widget reload. No source text is sent out.
    public static func create(input: ItemFormInput, session: Session) async throws -> MutationOutcome {
        guard session.ledgers.contains(where: { $0.id == input.ledgerIdentifier }) else {
            throw ShareItemStoreAccess.Failure.notPrepared
        }
        let access = session.access
        let authorization = session.authorization
        let storage = session.storage
        let installation = session.installation
        try storage.validateMirror(digest: authorization.policyDigest)
        #if !DEBUG
        // Only the containing app refreshes or persists update evidence.
        let appURL = Bundle.main.bundleURL.deletingLastPathComponent().deletingLastPathComponent()
        guard let appBundle = Bundle(url: appURL) else {
            throw ShareItemStoreAccess.Failure.unavailable
        }
        let controller = try storage.retainedController(appBundle: appBundle)
        try await checkRetainedPolicy(
            controller: controller,
            allowsUnverifiedEditing: authorization.editingPolicy.allowsUnverifiedEditing
        )
        #endif
        return try commitVerifiedInput(
            input: input, installation: installation, access: access, authorization: authorization, storage: storage
        )
    }
}

extension ShareItemSaveOperations {
    /// Unlike the owner app, the extension cannot refresh retained evidence.
    static func checkRetainedPolicy(
        controller: MHRemoteUpdateController,
        allowsUnverifiedEditing: Bool
    ) async throws {
        do {
            try await controller.restore()
            try await controller.checkOperationAllowed(
                whenUnavailable: allowsUnverifiedEditing ? .allow : .block,
                refreshIfUnavailable: false
            )
            try Task.checkCancellation()
        } catch is CancellationError {
            throw CancellationError()
        } catch MHRemoteUpdateOperationError.updateRequired {
            throw RemoteUpdateError.updateRequired
        } catch {
            throw RemoteUpdateError.policyUnavailable
        }
    }

    /// Commits only after the same generation and evidence are revalidated.
    /// Existing canonical Operations own ledger validation, balance and rollback.
    static func commitVerifiedInput(
        input: ItemFormInput,
        installation: String,
        access: ShareItemStoreAccess,
        authorization: ShareItemStoreAccess.Authorization,
        storage: SharedRemoteUpdateStorage
    ) throws -> MutationOutcome {
        try Task.checkCancellation()
        return try access.withExtensionWriter(
            installation: installation, authorization: authorization.generation
        ) { context in
            try Task.checkCancellation()
            try storage.validateMirror(digest: authorization.policyDigest)
            try LedgerAccessOperations.requireEditing(
                [input.ledgerIdentifier], isPremium: authorization.editingPolicy.isPremium
            )
            return try ItemCreationOperations.createAndSaveWithOutcome(
                context: context,
                input: input,
                repeatMonthSelections: []
            ).outcome
        }
    }
}
#endif
