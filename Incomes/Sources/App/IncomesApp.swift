//
//  IncomesApp.swift
//  Incomes
//
//  Created by Hiromu Nakano on 2021/12/28.
//

import AppIntents
import MHAppRuntimeAds
import MHPlatform
import SwiftData
import SwiftUI
import TipKit

#if !os(macOS)
@main
#endif
struct IncomesApp: App {
    @State private var startupCoordinator: IncomesStartupCoordinator?

    #if DEBUG
    private let screenshotView: IncomesScreenshotView?
    #endif

    var body: some Scene {
        WindowGroup {
            standardContent
        }
        #if os(macOS)
        .keyboardShortcut("n", modifiers: [.command, .shift])
        .commands {
            IncomesMacCommands()
        }
        .defaultSize(width: IncomesLedgerLayout.windowWidth, height: IncomesLedgerLayout.windowHeight)
        #endif
    }

    @ViewBuilder private var standardContent: some View {
        #if DEBUG
        if let screenshotView {
            screenshotView
        } else {
            appContent
        }
        #else
        appContent
        #endif
    }

    @ViewBuilder private var appContent: some View {
        if let startupCoordinator {
            switch startupCoordinator.state {
            case .ready(let platformEnvironment):
                IncomesAppRootView(
                    platformEnvironment: platformEnvironment
                )
            case .recoveryRequired(let phase):
                IncomesStartupRecoveryView(phase: phase) {
                    startupCoordinator.retry()
                }
                .environment(startupCoordinator.logging)
            }
        }
    }

    @MainActor
    init() {
        #if DEBUG
        #if os(macOS)
        precondition(MHUserDefaultsSelection.incomes == .suite("Incomes.Development"))
        #endif
        if IncomesScreenshotSupport.isEnabled {
            screenshotView = .init()
            _startupCoordinator = .init(wrappedValue: nil)
            return
        }
        screenshotView = nil
        #endif

        #if os(macOS) && DEBUG
        let preferenceLifecycleOutcome = IncomesPreferenceLifecycle.runSynchronously(
            preserving: [IncomesIntentRouteStore.descriptor]
        )
        #else
        let preferenceLifecycleOutcome = IncomesPreferenceLifecycle.runSynchronously(
            preserving: MHAdsConsentStorage.currentDescriptors()
        )
        IncomesAppGroupUserDefaultsCleanup.removeUnknownKeys()
        #endif

        let preferenceStore = MHPreferenceStore()
        IncomesPreferenceLifecycle.initializeAnnouncementNotifications(in: preferenceStore)
        let logging = IncomesLogging.makeBootstrap()
        let startupLogger = IncomesLogging.logger(
            logging: logging,
            category: IncomesLogging.Category.appStartup,
            source: #fileID
        )

        startupLogger.notice("startup.begin")
        Self.recordPreferenceLifecycle(
            preferenceLifecycleOutcome,
            startupLogger: startupLogger
        )

        _startupCoordinator = .init(
            wrappedValue: .init(
                preferenceStore: preferenceStore,
                logging: logging,
                startupLogger: startupLogger
            )
        )
        #if !os(macOS) || !DEBUG
        IncomesShortcuts.updateAppShortcutParameters()
        #endif
    }
}

private extension IncomesApp {
    static func recordPreferenceLifecycle(
        _ outcome: MHPreferenceLifecycleOutcome,
        startupLogger: MHLogger
    ) {
        switch outcome.migrationOutcome {
        case .succeeded:
            let removedKeyCount = outcome.cleanupReports.reduce(0) { count, cleanupReport in
                count + cleanupReport.report.removedStorageKeys.count
            }
            startupLogger.notice(
                "preferences.prepared",
                metadata: IncomesLogging.metadata(
                    ("removed_key_count", IncomesLogging.count(removedKeyCount))
                )
            )
        case let .failed(error, failedStepID, _, _):
            let failureMetadata = IncomesLogging.metadata(
                ("failed_step_id", failedStepID)
            )
            startupLogger.error(
                "preferences.migration_failed",
                metadata: IncomesLogging.errorMetadata(error, context: failureMetadata)
            )
        }
    }
}
