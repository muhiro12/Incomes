import AppIntents
import Foundation
import MHPlatform
import SwiftData

/// Builds the app's data environment and keeps startup recoverable when it fails.
@MainActor
@Observable
final class IncomesStartupCoordinator {
    /// Startup phase the scene renders.
    enum State {
        /// The data environment is available.
        case ready(IncomesPlatformEnvironment)
        /// The stored data could not be opened and needs explicit recovery.
        case recoveryRequired(IncomesStartupFailurePhase)
    }

    private(set) var state: State
    let logging: MHLoggingBootstrap

    private let preferenceStore: MHPreferenceStore
    private let startupLogger: MHLogger

    init(
        preferenceStore: MHPreferenceStore,
        logging: MHLoggingBootstrap,
        startupLogger: MHLogger
    ) {
        self.preferenceStore = preferenceStore
        self.logging = logging
        self.startupLogger = startupLogger
        state = .recoveryRequired(.databaseMigration)
        state = makeState()
    }

    /// Repeats startup after a failure, without creating a second dataset.
    func retry() {
        startupLogger.notice("startup.retry_requested")
        state = makeState()
    }
}

private extension IncomesStartupCoordinator {
    func makeState() -> State {
        #if DEBUG
        let isICloudEnabled = false
        #else
        let isICloudEnabled = SubscriptionStateOperations.isICloudEnabled(store: preferenceStore)
        #endif
        startupLogger.notice(
            "platform_environment.build_requested",
            metadata: IncomesLogging.metadata(
                ("icloud_enabled", IncomesLogging.bool(isICloudEnabled))
            )
        )

        var failurePhase = IncomesStartupFailurePhase.databaseMigration
        do {
            let modelContainer = try prepareOwnerStore(
                isICloudEnabled: isICloudEnabled,
                failurePhase: &failurePhase
            )
            let platformEnvironment = IncomesPlatformEnvironmentFactory.make(
                modelContainer: modelContainer,
                platformMode: .production,
                logging: logging
            )
            #if os(iOS)
            configureShareAuthorization(platformEnvironment)
            #endif
            registerDependencies(platformEnvironment)
            recordCurrentAppVersion()
            startupLogger.notice("startup.ready")
            return .ready(platformEnvironment)
        } catch {
            logStartupFailure(
                error,
                phase: failurePhase,
                isICloudEnabled: isICloudEnabled
            )
            return .recoveryRequired(failurePhase)
        }
    }

    func prepareOwnerStore(
        isICloudEnabled: Bool,
        failurePhase: inout IncomesStartupFailurePhase
    ) throws -> ModelContainer {
        #if os(iOS)
        if let access = try? ShareItemStoreAccess.production() {
            return try access.prepareAppStore {
                try buildModelContainer(isICloudEnabled: isICloudEnabled, failurePhase: &failurePhase)
            }
        }
        #endif
        return try buildModelContainer(isICloudEnabled: isICloudEnabled, failurePhase: &failurePhase)
    }

    func buildModelContainer(
        isICloudEnabled: Bool,
        failurePhase: inout IncomesStartupFailurePhase
    ) throws -> ModelContainer {
        try prepareDatabase()
        failurePhase = .modelContainer
        let modelContainer = try IncomesPlatformEnvironmentFactory.makeAppModelContainer(
            isICloudEnabled: isICloudEnabled
        )
        startupLogger.notice("model_container.created")
        try LedgerOperations.prepareDefaultLedger(
            context: modelContainer.mainContext,
            lastLaunchedAppVersion: preferenceStore.string(for: \.lastLaunchedAppVersion) ?? ""
        )
        #if DEBUG
        try IncomesUISmokeLaunchSupport.prepareIfNeeded(
            modelContainer: modelContainer,
            logger: startupLogger
        )
        #endif
        return modelContainer
    }

    func prepareDatabase() throws {
        #if DEBUG
        try IncomesStartupDebugOptions.failIfRequested(phase: .databaseMigration)
        #else
        startupLogger.notice("database_migration.begin")
        try DatabaseMigrator.migrateSQLiteFilesIfNeeded()
        startupLogger.notice("database_migration.completed")
        #endif
    }

    func recordCurrentAppVersion() {
        guard let currentAppVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String else {
            return
        }
        preferenceStore.set(currentAppVersion, for: \.lastLaunchedAppVersion)
        startupLogger.notice(
            "app_version.recorded",
            metadata: IncomesLogging.metadata(("app_version", currentAppVersion))
        )
    }

    #if os(iOS)
    func configureShareAuthorization(_ environment: IncomesPlatformEnvironment) {
        do {
            let access = try ShareItemStoreAccess.production()
            let storage = try SharedRemoteUpdateStorage.production(appBundle: .main)
            let installation = try ShareItemStoreAccess.installationIdentity(bundle: .main)
            let publisher = ShareItemAuthorizationPublisher(
                access: access,
                storage: storage,
                installation: installation,
                container: environment.modelContainer
            ) { [preferenceStore] in
                .init(
                    isPremium: preferenceStore.bool(for: \.isSubscribeOn),
                    allowsUnverifiedEditing: preferenceStore.bool(for: \.allowsUnverifiedEditing)
                )
            }
            try environment.remoteConfigurationService.scheduledUpdates.installShareAuthorizationPublisher(
                publisher
            ) { [startupLogger] error in
                startupLogger.error(
                    "share.authorization_publication_failed",
                    metadata: IncomesLogging.errorMetadata(error)
                )
            }
        } catch {
            // Store preparation removed previous readiness. Host startup stays
            // available, while the extension cannot accept stale authorization.
            startupLogger.error("share.authorization_setup_failed", metadata: IncomesLogging.errorMetadata(error))
        }
    }
    #endif

    func registerDependencies(_ platformEnvironment: IncomesPlatformEnvironment) {
        #if os(macOS)
        IncomesLocalMCPAccess.shared.configure(platformEnvironment)
        #endif
        AppDependencyManager.shared.add {
            platformEnvironment.logging
        }
        AppDependencyManager.shared.add {
            platformEnvironment.modelContainer
        }
        AppDependencyManager.shared.add {
            platformEnvironment.notificationService
        }
        AppDependencyManager.shared.add {
            platformEnvironment.remoteConfigurationService
        }
        startupLogger.notice("startup.dependencies_registered")
    }

    func logStartupFailure(
        _ error: any Error,
        phase: IncomesStartupFailurePhase,
        isICloudEnabled: Bool
    ) {
        let startupFailureMetadata = IncomesLogging.metadata(
            ("phase", phase.loggingName),
            ("icloud_enabled", IncomesLogging.bool(isICloudEnabled))
        )
        startupLogger.critical(
            "startup.failed",
            metadata: IncomesLogging.errorMetadata(error, context: startupFailureMetadata)
        )
    }
}
