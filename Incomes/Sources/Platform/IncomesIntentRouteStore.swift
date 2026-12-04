import Foundation
import MHPlatform

enum IncomesIntentRouteStore {
    static let appGroupStorageDescriptor = MHRawStorageDescriptor(
        storageKey: IncomesUserDefaultsKeys.AppGroup.pendingDeepLinkURL.rawValue,
        defaultSelection: .suite(AppGroup.id)
    )

    static let shared = MHDeepLinkStore(key: appGroupStorageDescriptor)
}
