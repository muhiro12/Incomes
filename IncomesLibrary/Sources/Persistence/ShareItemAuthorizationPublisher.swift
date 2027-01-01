#if os(iOS)
import Foundation
import SwiftData

/// Owner-side generation coordinator. Overlapping asynchronous refreshes leave
/// no published authorization until all refreshes have ended successfully.
@preconcurrency
@MainActor
public final class ShareItemAuthorizationPublisher {
    private let access: ShareItemStoreAccess
    private let storage: SharedRemoteUpdateStorage
    private let installation: String
    private let container: ModelContainer
    private let editingPolicy: () -> ShareItemStoreAccess.EditingPolicy
    private var refreshes: Set<UUID> = []
    private var hasFailedRefresh = false
    private var hasPreparedEvidence = false

    /// Connects the prepared owner container and its current effective policy.
    public init(
        access: ShareItemStoreAccess,
        storage: SharedRemoteUpdateStorage,
        installation: String,
        container: ModelContainer,
        editingPolicy: @escaping () -> ShareItemStoreAccess.EditingPolicy
    ) {
        self.access = access
        self.storage = storage
        self.installation = installation
        self.container = container
        self.editingPolicy = editingPolicy
    }

    /// Begin before any operation that can update retained evidence. No file
    /// lock remains held while the controller performs asynchronous work.
    public func beginRefresh() throws -> UUID {
        try access.invalidateReadiness()
        if refreshes.isEmpty {
            hasFailedRefresh = false
        }
        let token = UUID()
        refreshes.insert(token)
        return token
    }

    /// Call exactly once on every exit (including failure and cancellation).
    /// A failure in any overlapping refresh keeps sharing blocked until a
    /// later successful cycle.
    public func endRefresh(_ token: UUID, succeeded: Bool) throws {
        guard refreshes.remove(token) != nil else {
            throw ShareItemStoreAccess.Failure.notPrepared
        }
        hasFailedRefresh = hasFailedRefresh || !succeeded
        guard refreshes.isEmpty else {
            return
        }
        hasPreparedEvidence = !hasFailedRefresh
        try publishIfPermitted()
    }

    /// Invalidate before mutating the device-local entitlement or exception,
    /// then publish the effective current state if evidence was prepared.
    public func performEditingPolicyChange(
        onPublicationFailure: (any Error) -> Void,
        _ update: () -> Void
    ) throws {
        try access.invalidateReadiness()
        update()
        do {
            try publishIfPermitted()
        } catch {
            // The preference update committed. Never replay it after a failure
            // to publish sharing authorization; readiness remains unavailable.
            onPublicationFailure(error)
        }
    }

    private func publishIfPermitted() throws {
        guard refreshes.isEmpty, hasPreparedEvidence else {
            return
        }
        try access.publishOwnerAuthorization(
            installation: installation, container: container, storage: storage, editingPolicy: editingPolicy()
        )
    }
}
#endif
