import Foundation
import MHPlatformCore

/// Coordinates preference migration and cleanup for Incomes-owned preference descriptors.
public enum IncomesPreferenceLifecycle {
    /// Keep the logging toggle in the same domain as its session snapshots.
    public static let diagnosticMode = MHBoolPreferenceDescriptor(
        storageKey: MHBoolPreferenceDescriptor.diagnosticMode.storageKey,
        defaultSelection: .incomes,
        default: MHBoolPreferenceDescriptor.diagnosticMode.defaultValue
    )

    /// Persistent state descriptor used by the shared preference lifecycle service.
    public static let migrationStateDescriptor = MHPreferenceMigrationStateDescriptor(
        storageKey: IncomesUserDefaultsKeys.Standard.preferenceMigrationState.rawValue,
        defaultSelection: .incomes
    )

    #if os(macOS) && DEBUG
    /// Mac development builds deliver intent routes without the shared defaults suite.
    public static let developmentRoute = MHRawStorageDescriptor(
        storageKey: IncomesUserDefaultsKeys.AppGroup.pendingDeepLinkURL.rawValue,
        defaultSelection: .incomes
    )
    #endif

    /// Complete current storage allowlist and migration-state slot for app startup.
    public static let registry = makeRegistry()

    /// Carry the previous notification choice forward once, before either category can be edited.
    public static func initializeAnnouncementNotifications(in preferences: MHPreferenceStore) {
        guard !preferences.contains(MHPreferenceDescriptors().announcementNotifications) else {
            return
        }
        let previous = preferences.string(for: \.notificationSettings).flatMap(NotificationSettings.init(rawValue:))
        preferences.set(previous?.isEnabled ?? true, for: \.announcementNotifications)
    }

    /// Adds platform-owned storage to the startup allowlist without importing its SDKs.
    public static func makeRegistry(
        preserving additionalDescriptors: [MHRawStorageDescriptor] = []
    ) -> MHPreferenceRegistry {
        .init(
            descriptors: currentDescriptors() + additionalDescriptors,
            migrationStateDescriptor: migrationStateDescriptor
        )
    }

    /// Runs the preference lifecycle synchronously before app-owned preference access begins.
    public static func runSynchronously(
        standardDomainName: String? = Bundle.main.bundleIdentifier,
        preserving additionalDescriptors: [MHRawStorageDescriptor] = []
    ) -> MHPreferenceLifecycleOutcome {
        makeRegistry(preserving: additionalDescriptors).runSynchronously(
            standardDomainName: standardDomainName
        )
    }
}

private extension IncomesPreferenceLifecycle {
    /// Exact keys that StoreKit writes to the app's standard defaults domain.
    static let storeKitStorageKeys = [
        "SKSubscriptionStatusUpdatesLastChecked",
        "SKTransactionUpdatesLastChecked"
    ]

    static func currentDescriptors() -> [any MHStorageDescriptorProtocol] {
        let descriptors = MHPreferenceDescriptors()
        let appDescriptors: [any MHStorageDescriptorProtocol] = [
            descriptors.isSubscribeOn,
            descriptors.isICloudOn,
            diagnosticMode,
            descriptors.allowsUnverifiedEditing,
            descriptors.readAnnouncementIDs,
            descriptors.announcementNotifications,
            descriptors.announcementDelivery,
            descriptors.currencyCode,
            descriptors.lastLaunchedAppVersion,
            descriptors.notificationSettings,
            IncomesLogSnapshotStorage.descriptors.current,
            IncomesLogSnapshotStorage.descriptors.previous
        ]
        #if os(macOS) && DEBUG
        return appDescriptors + [developmentRoute]
        #else
        let externalDescriptors = storeKitStorageKeys.map { storageKey in
            MHRawStorageDescriptor(
                storageKey: storageKey,
                defaultSelection: .incomes
            )
        }
        return appDescriptors + externalDescriptors
        #endif
    }
}
