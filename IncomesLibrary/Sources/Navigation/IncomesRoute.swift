/// Canonical in-app destinations that can be represented by external URLs.
public enum IncomesRoute: Equatable, Sendable {
    case home
    case settings
    case settingsSubscription
    case settingsNotifications
    case settingsAnnouncements(id: String?)
    case settingsLicense
    case settingsDebug
    case yearSummary(Int)
    case yearlyDuplication
    case duplicateTags
    case orphanTags
    case year(Int)
    case month(year: Int, month: Int)
    case item(String)
    case ledger(String)
    case ledgerMonth(String, year: Int, month: Int)
    case search(query: String?)
}
