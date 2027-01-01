import Foundation
import MHPlatformCore
import Observation

/// Shares scheduled update evidence between presentation and data-mutation adapters.
@preconcurrency
@MainActor
@Observable
public final class RemoteUpdateOperations {
    /// Whether the app has chosen scheduled update enforcement.
    public let isEnabled: Bool
    /// The latest diagnostic snapshot, shared by presentation and mutation adapters.
    public private(set) var evaluation: MHRemoteUpdateEvaluation?

    /// The status to present once evidence has been evaluated or configuration has failed.
    public var evaluatedDecision: MHRemoteUpdateDecision? {
        evaluation?.decision ?? (configurationError == nil ? nil : .unavailable)
    }

    /// Observed update status; an explicit local exception does not change the evidence.
    public var decision: MHRemoteUpdateDecision {
        evaluatedDecision ?? .unavailable
    }

    private let controller: MHRemoteUpdateController?
    private let configurationError: (any Error)?
    private let allowsUnverifiedEditing: () -> Bool

    #if os(iOS)
    @ObservationIgnored private var shareAuthorizationPublisher: ShareItemAuthorizationPublisher?
    @ObservationIgnored private var shareAuthorizationFailure: ((any Error) -> Void)?
    #endif

    /// Disables networking and update enforcement for previews and isolated environments.
    public init() {
        isEnabled = false
        controller = nil
        configurationError = nil
        allowsUnverifiedEditing = { false }
    }

    /// Enables enforcement using one package-owned controller for this environment.
    public init(
        controller: MHRemoteUpdateController,
        allowsUnverifiedEditing: @escaping () -> Bool = { false }
    ) {
        isEnabled = true
        self.controller = controller
        configurationError = nil
        self.allowsUnverifiedEditing = allowsUnverifiedEditing
    }

    /// Keeps a failed configuration blocking instead of implicitly allowing mutations.
    public init(configurationError: any Error) {
        isEnabled = true
        controller = nil
        self.configurationError = configurationError
        allowsUnverifiedEditing = { false }
    }

    /// Restores and refreshes evidence using the package's standard recovery sequence.
    @discardableResult
    public func prepare() async throws -> MHRemoteUpdateController.Preparation? {
        try Task.checkCancellation()
        if let configurationError {
            throw configurationError
        }
        guard let controller else {
            return nil
        }
        return try await withShareAuthorizationRefresh {
            let preparation = try await controller.prepare()
            evaluation = preparation.evaluation
            return preparation
        }
    }

    /// Checks update evidence and the current local exception immediately before a data write.
    public func checkMutationAllowed() async throws {
        try Task.checkCancellation()
        guard isEnabled else {
            return
        }
        guard let controller else {
            throw RemoteUpdateError.policyUnavailable
        }
        try await withShareAuthorizationRefresh {
            try await checkMutationAllowed(controller: controller)
        }
    }

    private func checkMutationAllowed(controller: MHRemoteUpdateController) async throws {
        do {
            try await controller.checkOperationAllowed(
                for: allowsUnverifiedEditing() ? .allowWhenUnavailable : .requireConfirmation
            )
            evaluation = await controller.evaluation()
            try Task.checkCancellation()
            try decision.checkOperationAllowed(whenUnavailable: allowsUnverifiedEditing() ? .allow : .block)
        } catch {
            evaluation = await controller.evaluation()
            if error is CancellationError || Task.isCancelled {
                throw CancellationError()
            }
            if (error as? MHRemoteUpdateOperationError) == .updateRequired || decision == .updateRequired {
                throw RemoteUpdateError.updateRequired
            }
            if allowsUnverifiedEditing(), decision == .unavailable {
                return
            }
            throw RemoteUpdateError.policyUnavailable
        }
    }

    /// Runs a synchronous mutation and its success effects without another suspension after confirmation.
    public func performMutation<Value>(
        _ operation: () throws -> Value
    ) async throws -> Value {
        try await checkMutationAllowed()
        try Task.checkCancellation()
        return try operation()
    }
}

extension RemoteUpdateOperations {
    #if os(iOS)
    /// Connects the production owner to generation publication. The app must
    /// prepare the database and invalidate prior readiness before installing it.
    public func installShareAuthorizationPublisher(
        _ publisher: ShareItemAuthorizationPublisher,
        onFailure: @escaping (any Error) -> Void
    ) throws {
        shareAuthorizationPublisher = publisher
        shareAuthorizationFailure = onFailure
        if !isEnabled {
            let token = try publisher.beginRefresh()
            try publisher.endRefresh(token, succeeded: true)
        }
    }
    #endif

    /// Serializes effective owner-side preference updates with the share writer.
    public func performEditingPolicyChange(_ operation: () -> Void) async throws {
        #if os(iOS)
        if let publisher = shareAuthorizationPublisher {
            try await retryBusy {
                try publisher.performEditingPolicyChange(
                    onPublicationFailure: { shareAuthorizationFailure?($0) },
                    operation
                )
            }
            return
        }
        #endif
        try Task.checkCancellation()
        operation()
    }

    private func withShareAuthorizationRefresh<Value>(_ operation: () async throws -> Value) async throws -> Value {
        #if os(iOS)
        if let publisher = shareAuthorizationPublisher {
            let token = try await retryBusy { try publisher.beginRefresh() }
            do {
                let value = try await operation()
                finishShareRefresh(publisher, token: token, succeeded: true)
                return value
            } catch {
                finishShareRefresh(publisher, token: token, succeeded: false)
                throw error
            }
        }
        #endif
        return try await operation()
    }

    #if os(iOS)
    private func finishShareRefresh(_ publisher: ShareItemAuthorizationPublisher, token: UUID, succeeded: Bool) {
        do {
            // Invalidation already happened; a publication failure leaves the
            // extension unavailable without changing the host's policy result.
            try publisher.endRefresh(token, succeeded: succeeded)
        } catch {
            shareAuthorizationFailure?(error)
        }
    }

    private func retryBusy<Value>(_ operation: () throws -> Value) async throws -> Value {
        while true {
            try Task.checkCancellation()
            do {
                return try operation()
            } catch ShareItemStoreAccess.Failure.busy {
                try await Task.sleep(for: .milliseconds(100))
            }
        }
    }
    #endif
}
