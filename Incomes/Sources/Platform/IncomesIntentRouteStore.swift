import Foundation
import MHPlatform

enum IncomesIntentRouteStore {
    static let descriptor = MHRawStorageDescriptor(
        storageKey: IncomesUserDefaultsKeys.AppGroup.pendingDeepLinkURL.rawValue,
        defaultSelection: selection
    )

    static let shared = MHDeepLinkStore(key: descriptor)

    private static var selection: MHUserDefaultsSelection {
        #if os(macOS) && DEBUG
        .incomes
        #else
        .suite(AppGroup.id)
        #endif
    }
}
