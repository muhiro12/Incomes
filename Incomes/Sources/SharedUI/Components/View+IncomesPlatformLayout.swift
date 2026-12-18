import SwiftUI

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
