import SwiftUI

struct MainNavigationSidebarToolbarContent: ToolbarContent {
    let isCompact: Bool
    let ledgerMenu: LedgerSelectionMenu?
    let openSearch: () -> Void
    let openSettings: () -> Void

    var body: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            ActiveAnnouncements { announcements in
                Button(
                    "Settings",
                    systemImage: settingsSymbol(hasAnnouncements: !announcements.isEmpty),
                    action: openSettings
                )
                .badge(announcements.count)
                .accessibilityHint(
                    Text("Current announcements: \(announcements.count)"),
                    isEnabled: !announcements.isEmpty
                )
            }
        }
        if let ledgerMenu, ledgerMenu.hasMultipleLedgers {
            ToolbarItem(placement: .topBarLeading) {
                ledgerMenu.toolbarButton
            }
        }
        if isCompact {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Search", systemImage: "magnifyingglass", action: openSearch)
            }
        }
        TodayStatusToolbarItem()
        if #available(iOS 26.0, *) {
            ToolbarSpacer(.fixed, placement: .topBarTrailing)
        }
        CreateItemToolbarContent()
    }

    private func settingsSymbol(hasAnnouncements: Bool) -> String {
        if #available(iOS 26, *) {
            return "gear"
        }
        return hasAnnouncements ? "gear.badge" : "gear"
    }
}
