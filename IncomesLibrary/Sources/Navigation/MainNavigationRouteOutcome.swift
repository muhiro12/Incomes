import Foundation
import SwiftData

/// Resolved outcome used to drive the app's main navigation state.
public enum MainNavigationRouteOutcome {
    /// Shows the main destination with an optional year tag and selected subtag.
    case destination(
            yearTagID: Tag.ID?,
            selectedTag: Tag?
         )
    /// Opens search with an optional prefilled query and resolved result filter.
    case search(
            query: String?,
            predicate: ItemPredicate?
         )
    /// Opens the settings root screen.
    case settings
    /// Opens the subscription settings screen.
    case settingsSubscription
    /// Opens notification preferences for payments and announcements.
    case settingsNotifications
    /// Opens a single active announcement or the current announcements list.
    case settingsAnnouncements(id: String?)
    /// Opens the license settings screen.
    case settingsLicense
    /// Opens the debug settings screen.
    case settingsDebug
    /// Opens the yearly duplication flow.
    case yearlyDuplication
    /// Opens duplicate-tag management.
    case duplicateTags
    /// Opens orphan-tag review.
    case orphanTags
    /// Opens the detail screen for the specified item.
    case itemDetail(itemID: PersistentIdentifier)
}
