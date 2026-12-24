import Foundation
import MHPlatform

enum IncomesLogging {
    enum Category {
        nonisolated static let appIntent = "AppIntent"
        nonisolated static let appStartup = "AppStartup"
        nonisolated static let dataMaintenance = "data_maintenance"
        nonisolated static let inference = "Inference"
        nonisolated static let itemMutation = "ItemMutation"
        nonisolated static let mainNavigationSidebar = "MainNavigationSidebar"
        nonisolated static let mainNavigationYearDeletion = "MainNavigationYearDeletion"
        nonisolated static let notification = "Notification"
        nonisolated static let notificationRoute = "NotificationRoute"
        nonisolated static let remoteConfiguration = "RemoteConfiguration"
        nonisolated static let reviewFlow = "ReviewFlow"
        nonisolated static let routeExecution = "RouteExecution"
        nonisolated static let watchSync = "WatchSync"
        nonisolated static let yearlyDuplication = "YearlyDuplication"
    }

    @MainActor
    static func makeBootstrap() -> MHLoggingBootstrap {
        .init(
            diagnosticModePreference: IncomesPreferenceLifecycle.diagnosticMode,
            policy: .releaseDefault,
            subsystem: Bundle.main.bundleIdentifier,
            snapshotStorageDescriptors: IncomesLogSnapshotStorage.descriptors
        )
    }

    @MainActor
    static func makePreviewBootstrap() -> MHLoggingBootstrap {
        guard let preferences = UserDefaults(suiteName: "Incomes.Preview.\(UUID().uuidString)") else {
            preconditionFailure("Failed to prepare preview preferences")
        }
        return .init(
            diagnosticModePreference: .diagnosticMode,
            preferenceStore: .init(userDefaults: preferences)
        )
    }

    @MainActor
    static func logger(
        logging: MHLoggingBootstrap,
        category: String,
        source: String = #fileID
    ) -> MHLogger {
        logging.logger(
            category: category,
            source: source
        )
    }

    nonisolated static func metadata(
        _ pairs: (String, String?)...
    ) -> [String: String] {
        MHLogMetadata.metadata(pairs)
    }

    nonisolated static func bool(_ value: Bool) -> String {
        value ? "true" : "false"
    }

    nonisolated static func count(_ value: Int) -> String {
        String(value)
    }

    nonisolated static func optionalInt(_ value: Int?) -> String? {
        value.map(String.init)
    }

    nonisolated static func presence(_ value: String?) -> String {
        guard let value,
              value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false else {
            return "missing"
        }
        return "present"
    }

    nonisolated static func errorMetadata(
        _ error: any Error,
        context: [String: String] = [:]
    ) -> [String: String] {
        let errorValue = error as NSError
        let details = metadata(
            ("error_type", String(describing: type(of: error))),
            ("error_domain", errorValue.domain),
            ("error_code", String(errorValue.code))
        )
        return context.merging(details) { current, _ in
            current
        }
    }
}
