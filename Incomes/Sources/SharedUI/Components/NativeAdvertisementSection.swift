#if os(iOS)
import MHDesign
import MHPlatform
import SwiftUI

struct NativeAdvertisementSection: View {
    @Environment(MHAppRuntime.self)
    private var appRuntime
    @Environment(\.mhDesignMetrics)
    private var designMetrics
    @State private var isAdVisible = false

    let layout: MHNativeAdLayout

    var body: some View {
        Section {
            appRuntime.nativeAdView(layout: layout)
                .onGeometryChange(for: Bool.self) { geometry in
                    geometry.size.height > .zero
                } action: { isVisible in
                    isAdVisible = isVisible
                }
                .padding(.horizontal, designMetrics.spacing.inline)
                .padding(.vertical, isAdVisible ? designMetrics.spacing.inline : .zero)
                .listRowInsets(.init())
                .listRowBackground(isAdVisible ? Color(uiColor: .secondarySystemGroupedBackground) : .clear)
                .listRowSeparator(.hidden)
        }
    }
}
#endif
