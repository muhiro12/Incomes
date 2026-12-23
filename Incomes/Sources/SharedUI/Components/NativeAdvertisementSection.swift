#if os(iOS)
import GoogleMobileAdsWrapper
import MHDesign
import MHPlatform
import SwiftUI

/// The wrapper exposes request failures separately from a temporarily empty layout.
struct NativeAdvertisementSection: View {
    @Environment(\.mhDesignMetrics)
    private var designMetrics
    @State private var isInitialized = false
    @State private var isAdVisible = false

    let unit: String
    let layout: MHNativeAdLayout
    let onFailure: () -> Void

    var body: some View {
        Section {
            advertisement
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
                .task {
                    do {
                        try await GoogleMobileAdsController.start()
                        try Task.checkCancellation()
                        isInitialized = true
                    } catch is CancellationError {
                        return
                    } catch {
                        onFailure()
                    }
                }
        }
    }

    @ViewBuilder private var advertisement: some View {
        if isInitialized {
            NativeAdView(
                adUnitID: unit,
                layout: layout == .media ? .media : .compact,
                onLoadStateChange: handleLoad
            )
        } else {
            Color.clear.frame(height: .zero)
        }
    }

    private func handleLoad(_ state: NativeAdLoadState) {
        if state == .failed {
            onFailure()
        }
    }
}
#endif
