import Foundation
import MHPlatformCore

public extension MHUserDefaultsSelection {
    /// The host selects the preference domain for all app-owned descriptors.
    static let incomes: Self = {
        #if DEBUG
        if let suite = Bundle.main.object(forInfoDictionaryKey: "IncomesDevelopmentPreferencesSuite") as? String {
            return .suite(suite)
        }
        #endif
        return .standard
    }()
}

/// App-owned preference descriptors backed by `UserDefaults`.
public extension MHPreferenceDescriptors {
    /// Explicit device-local permission to edit while update requirements are unavailable.
    var allowsUnverifiedEditing: MHBoolPreferenceDescriptor {
        .init(
            storageKey: IncomesUserDefaultsKeys.Standard.allowsUnverifiedEditing.rawValue,
            defaultSelection: .incomes,
            default: false
        )
    }

    /// Last resolved subscription access, retained while verification is unresolved.
    var isSubscribeOn: MHBoolPreferenceDescriptor {
        .init(
            storageKey: IncomesUserDefaultsKeys.Standard.isSubscribeOn.rawValue,
            defaultSelection: .incomes,
            default: false
        )
    }

    /// The person's saved iCloud choice, independent of subscription access and active configuration.
    var isICloudOn: MHBoolPreferenceDescriptor {
        .init(
            storageKey: IncomesUserDefaultsKeys.Standard.isICloudOn.rawValue,
            defaultSelection: .incomes,
            default: false
        )
    }

    /// Whether to remind this person about unread announcements.
    var announcementNotifications: MHBoolPreferenceDescriptor {
        .init(
            storageKey: IncomesUserDefaultsKeys.Standard.announcementNotifications.rawValue,
            defaultSelection: .incomes,
            default: true
        )
    }

    /// Tracks a single pending reminder and the announcements already covered.
    var announcementDelivery: MHCodablePreferenceDescriptor<AnnouncementDeliveryState> {
        .init(storageKey: IncomesUserDefaultsKeys.Standard.announcementDelivery.rawValue, defaultSelection: .incomes)
    }

    /// IDs of published announcements already viewed on this device.
    var readAnnouncementIDs: MHCodablePreferenceDescriptor<Set<String>> {
        .init(
            storageKey: IncomesUserDefaultsKeys.Standard.readAnnouncementIDs.rawValue,
            defaultSelection: .incomes
        )
    }

    /// Currency code preference persisted in app preferences.
    var currencyCode: MHStringPreferenceDescriptor {
        .init(
            storageKey: IncomesUserDefaultsKeys.Standard.currencyCode.rawValue,
            defaultSelection: .incomes
        )
    }

    /// Last launched app version persisted in app preferences.
    var lastLaunchedAppVersion: MHStringPreferenceDescriptor {
        .init(
            storageKey: IncomesUserDefaultsKeys.Standard.lastLaunchedAppVersion.rawValue,
            defaultSelection: .incomes
        )
    }

    /// Notification settings payload persisted in app preferences.
    var notificationSettings: MHStringPreferenceDescriptor {
        .init(
            storageKey: IncomesUserDefaultsKeys.Standard.notificationSettings.rawValue,
            defaultSelection: .incomes
        )
    }
}
