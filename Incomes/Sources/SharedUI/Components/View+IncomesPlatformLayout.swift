import SwiftUI

enum IncomesLedgerLayout {
    #if os(macOS)
    static let windowWidth: CGFloat = 1_024
    static let windowHeight: CGFloat = 768
    static let sidebarMinimum: CGFloat = 252
    static let sidebarIdeal: CGFloat = 274
    static let sidebarMaximum: CGFloat = 380
    static let itemMinimumHeight: CGFloat? = 36
    static let amountFont = Font.body
    static let chartHeight: CGFloat = 168
    #else
    static let itemMinimumHeight: CGFloat? = nil
    static let amountFont = Font.footnote
    static let chartHeight: CGFloat = 240
    #endif
}

extension EnvironmentValues {
    var incomesUsesCompactWidth: Bool {
        #if os(macOS)
        false
        #else
        horizontalSizeClass == .compact
        #endif
    }
}

extension View {
    func incomesInlineNavigationTitle() -> some View {
        #if os(macOS)
        self
        #else
        navigationBarTitleDisplayMode(.inline)
        #endif
    }
}

extension ToolbarItemPlacement {
    static var incomesLeading: Self {
        #if os(macOS)
        .navigation
        #else
        .topBarLeading
        #endif
    }

    static var incomesTrailing: Self {
        #if os(macOS)
        .primaryAction
        #else
        .topBarTrailing
        #endif
    }
}

extension Color {
    static var incomesGroupedBackground: Self {
        #if os(macOS)
        .init(nsColor: .windowBackgroundColor)
        #else
        .init(.systemGroupedBackground)
        #endif
    }

    static var incomesGroupedControl: Self {
        #if os(macOS)
        .init(nsColor: .controlBackgroundColor)
        #else
        .init(.secondarySystemGroupedBackground)
        #endif
    }
}
