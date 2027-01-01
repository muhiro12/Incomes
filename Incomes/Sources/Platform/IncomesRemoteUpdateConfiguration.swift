import Foundation
import MHPlatform

enum IncomesRemoteUpdateConfiguration {
    private typealias AnnouncementResponse = MHRemoteConfigResponse<MHRemoteConfigSection<MHAnnouncementFeed>>

    static let configurationURLString = SharedRemoteUpdateStorage.configurationURL
    static let appStoreID = SharedRemoteUpdateStorage.appStoreID
    static let appStoreURL = URL(string: "https://apps.apple.com/app/id1584472982")

    static let announcements = IncomesAnnouncements(preferences: .init())
    static let operations: RemoteUpdateOperations = makeOperations()

    private static func makeOperations() -> RemoteUpdateOperations {
        #if DEBUG
        // The published update and announcement feed validates the Release bundle ID.
        return .init()
        #else
        guard Bundle.main.bundleIdentifier?.contains("playgrounds") != true,
              ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] != "1" else {
            return .init()
        }
        guard let configurationURL = URL(string: configurationURLString) else {
            return .init(configurationError: MHRemoteUpdateController.Failure.invalidConfiguration)
        }
        do {
            let (responses, continuation) = AsyncStream<AnnouncementResponse>
                .makeStream()
            let controller = try MHRemoteUpdateController(
                appStoreID: appStoreID,
                configurationURL: configurationURL,
                storefront: SharedRemoteUpdateStorage.storefront
            ) { response in
                continuation.yield(response)
            }
            Task {
                for await response in responses {
                    announcements.receive(response)
                }
            }
            return .init(controller: controller) {
                MHPreferenceStore().bool(for: \.allowsUnverifiedEditing)
            }
        } catch {
            return .init(configurationError: error)
        }
        #endif
    }
}
