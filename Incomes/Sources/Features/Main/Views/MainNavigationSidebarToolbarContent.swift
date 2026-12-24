import SwiftUI

struct MainNavigationSidebarToolbarContent: ToolbarContent {
    let isCompact: Bool
    let ledgerMenu: LedgerSelectionMenu?
    let openSearch: () -> Void
    let openSettings: () -> Void

    var body: some ToolbarContent {
        ToolbarItem(placement: .incomesLeading) {
            ActiveAnnouncements { _, unreadCount in
                Button(
                    "Settings",
                    systemImage: settingsSymbol(hasUnreadAnnouncements: unreadCount > 0),
                    action: openSettings
                )
                .badge(unreadCount)
                .accessibilityHint(
                    Text("Unread announcements: \(unreadCount)"),
                    isEnabled: unreadCount > 0
                )
            }
        }
        if let ledgerMenu, ledgerMenu.hasMultipleLedgers {
            ToolbarItem(placement: .incomesLeading) {
                ledgerMenu.toolbarButton
            }
        }
        // On iOS 26 and later, searchable provides its own toolbar search control.
        if isCompact {
            if #unavailable(iOS 26.0) {
                ToolbarItem(placement: .incomesTrailing) {
                    Button("Search", systemImage: "magnifyingglass", action: openSearch)
                }
            }
        }
        TodayStatusToolbarItem()
        if #available(iOS 26.0, macOS 26.0, *) {
            ToolbarSpacer(.fixed, placement: .incomesTrailing)
        }
        CreateItemToolbarContent()
    }

    private func settingsSymbol(hasUnreadAnnouncements: Bool) -> String {
        if #available(iOS 26, macOS 26, *) {
            return "gear"
        }
        return hasUnreadAnnouncements ? "gear.badge" : "gear"
    }
}
