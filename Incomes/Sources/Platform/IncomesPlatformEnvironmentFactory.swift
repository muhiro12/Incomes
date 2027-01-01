import MHPlatform
import SwiftData

enum IncomesPlatformEnvironmentFactory {
    @MainActor
    static func makeAppModelContainer(
        isICloudEnabled: Bool
    ) throws -> ModelContainer {
        #if DEBUG
        try IncomesStartupDebugOptions.failIfRequested(phase: .modelContainer)
        return try DevelopmentStore.makeContainer(
            automaticallySeedsSampleData: IncomesStartupDebugOptions.automaticallySeedsSampleData
        )
        #else
        return try ModelContainerFactory.make(
            configuration: .init(
                url: Database.url,
                cloudKitDatabase: isICloudEnabled ? .automatic : .none
            )
        )
        #endif
    }

    static func makePreviewModelContainer() throws -> ModelContainer {
        try ModelContainerFactory.inMemory()
    }

    @MainActor
    static func make(
        modelContainer: ModelContainer,
        platformMode: IncomesPlatformMode,
        logging: MHLoggingBootstrap
    ) -> IncomesPlatformEnvironment {
        let routeInbox = makeRouteInbox()
        let routePipeline = makeRoutePipeline(
            routeInbox: routeInbox,
            logging: logging
        )
        let remoteConfigurationService = RemoteConfigurationService(
            logger: IncomesLogging.logger(
                logging: logging,
                category: IncomesLogging.Category.remoteConfiguration,
                source: #fileID
            ),
            scheduledUpdates: platformMode == .preview ? .init() : IncomesRemoteUpdateConfiguration.operations,
            announcements: platformMode == .preview
                ? IncomesAnnouncements()
                : IncomesRemoteUpdateConfiguration.announcements
        )
        let notificationService = NotificationService(
            modelContainer: modelContainer,
            permitsSystemRequests: platformMode == .production,
            remoteConfiguration: remoteConfigurationService,
            routeDestination: routePipeline.inbox,
            logging: logging
        )
        if platformMode == .production {
            remoteConfigurationService.announcements.didReceivePublication = { [weak notificationService] in
                Task { await notificationService?.requestAnnouncementPermissionIfNeeded() }
            }
        }
        let tipController = makeTipController(for: platformMode)
        let reviewFlow = IncomesReviewSupport.flow(
            context: .appActivation,
            logging: logging,
            source: #fileID
        )

        return .init(
            logging: logging,
            modelContainer: modelContainer,
            notificationService: notificationService,
            remoteConfigurationService: remoteConfigurationService,
            tipController: tipController,
            routeInbox: routeInbox,
            routePipeline: routePipeline,
            runtimeBootstrap: makeRuntimeBootstrap(
                configuration: makeAppConfiguration(for: platformMode),
                routePipeline: routePipeline,
                remoteConfigurationService: remoteConfigurationService,
                notificationService: notificationService,
                reviewFlow: reviewFlow
            )
        )
    }

    private static func makeAppConfiguration(
        for platformMode: IncomesPlatformMode
    ) -> MHAppConfiguration {
        .init(
            subscriptionProductIDs: IncomesMonetizationConfiguration.subscriptionProductIDs,
            nativeAdUnitID: nativeAdUnitID(for: platformMode),
            showsLicenses: true,
            adsConsent: IncomesMonetizationConfiguration.adsConsent
        )
    }

    @MainActor
    private static func makeRouteInbox() -> IncomesRouteInbox {
        .init(
            isDuplicate: { route, otherRoute in
                route == otherRoute
            },
            onFailure: { _, error in
                assertionFailure(error.localizedDescription)
            }
        )
    }

    @MainActor
    private static func makeRoutePipeline(
        routeInbox: IncomesRouteInbox,
        logging: MHLoggingBootstrap
    ) -> MHAppRoutePipeline<IncomesRoute> {
        MHAppRoutePipeline(
            routeLifecycle: MHRouteLifecycle<IncomesRoute>(
                logger: IncomesLogging.logger(
                    logging: logging,
                    category: IncomesLogging.Category.routeExecution,
                    source: #fileID
                ),
                initialReadiness: false
            ) { route, otherRoute in
                route == otherRoute
            },
            using: IncomesDeepLinkCodec.app,
            routeInbox: routeInbox,
            pendingSources: [IncomesIntentRouteStore.shared]
        ) { error in
            handleRoutePipelineFailure(
                error,
                logger: IncomesLogging.logger(
                    logging: logging,
                    category: IncomesLogging.Category.routeExecution,
                    source: #fileID
                )
            )
        }
    }

    @MainActor
    private static func handleRoutePipelineFailure(
        _ error: any Error,
        logger: MHLogger
    ) {
        logger.error(
            "route_pipeline.failure",
            metadata: IncomesLogging.errorMetadata(error)
        )
        assertionFailure(error.localizedDescription)
    }

    private static func makeTipController(
        for platformMode: IncomesPlatformMode
    ) -> IncomesTipController {
        let tipController = IncomesTipController()
        configureTipControllerIfNeeded(
            tipController,
            hideAllTipsForTesting: platformMode == .preview
        )
        return tipController
    }

    private static func nativeAdUnitID(
        for platformMode: IncomesPlatformMode
    ) -> String {
        switch platformMode {
        case .production:
            #if DEBUG
            IncomesMonetizationConfiguration.nativeAdUnitIDDev
            #else
            IncomesMonetizationConfiguration.nativeAdUnitID
            #endif
        case .preview:
            IncomesMonetizationConfiguration.nativeAdUnitIDDev
        }
    }

    @MainActor
    private static func makeRuntimeBootstrap(
        configuration: MHAppConfiguration,
        routePipeline: MHAppRoutePipeline<IncomesRoute>,
        remoteConfigurationService: RemoteConfigurationService,
        notificationService: NotificationService,
        reviewFlow: MHReviewFlow
    ) -> MHAppRuntimeBootstrap {
        .init(
            runtime: IncomesMonetizationConfiguration.makeRuntime(configuration: configuration),
            routePipeline: routePipeline,
            lifecyclePlan: .init(
                commonTasks: [
                    routePipeline.task(),
                    .init(name: "loadRemoteConfiguration") {
                        try? await remoteConfigurationService.load()
                    },
                    .init(name: "updateNotifications") {
                        await notificationService.update()
                    }
                ],
                activeTasks: [
                    .init(name: "requestReview") {
                        if !notificationService.suppressActivationReview {
                            _ = await reviewFlow.requestIfNeeded()
                        }
                    }
                ],
                skipFirstActivePhase: true
            )
        )
    }

    private static func configureTipControllerIfNeeded(
        _ tipController: IncomesTipController,
        hideAllTipsForTesting: Bool
    ) {
        do {
            try tipController.configureIfNeeded(
                hideAllTipsForTesting: hideAllTipsForTesting
            )
        } catch {
            #if DEBUG
            assertionFailure(error.localizedDescription)
            #endif
        }
    }
}
