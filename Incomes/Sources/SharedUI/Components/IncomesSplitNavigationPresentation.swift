import SwiftUI

/// Session-only presentation for a native two-column selection hierarchy.
struct IncomesSplitNavigationPresentation {
    var columnVisibility: NavigationSplitViewVisibility = .doubleColumn {
        didSet {
            if columnVisibility != oldValue {
                // A visibility change from the split view takes precedence over our recovery.
                visibilityBeforeRecovery = nil
            }
        }
    }

    var preferredCompactColumn: NavigationSplitViewColumn = .sidebar

    private var visibilityBeforeRecovery: NavigationSplitViewVisibility? = .automatic

    mutating func revealSelectionSource() {
        preferredCompactColumn = .sidebar
        guard columnVisibility != .doubleColumn else {
            return
        }
        let previousVisibility = columnVisibility
        columnVisibility = .doubleColumn
        visibilityBeforeRecovery = previousVisibility
    }

    mutating func revealDetail() {
        preferredCompactColumn = .detail
        if let visibilityBeforeRecovery {
            columnVisibility = visibilityBeforeRecovery
        }
    }
}
