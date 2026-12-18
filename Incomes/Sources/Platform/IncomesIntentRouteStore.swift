import Foundation
import MHPlatform

enum IncomesIntentRouteStore {
    #if os(macOS) && DEBUG
    static let shared = MHDeepLinkStore(key: IncomesPreferenceLifecycle.developmentRoute)
    #else
    static let appGroupStorageDescriptor = MHRawStorageDescriptor(
        storageKey: IncomesUserDefaultsKeys.AppGroup.pendingDeepLinkURL.rawValue,
        defaultSelection: .suite(AppGroup.id)
    )

    static let shared = MHDeepLinkStore(key: appGroupStorageDescriptor)
    #endif
}
