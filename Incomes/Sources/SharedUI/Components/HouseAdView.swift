import MHDesign
import SwiftUI

struct HouseAdView: View {
    private enum Metrics {
        static let iconSize: CGFloat = 48
        static let iconRadius: CGFloat = 11
        static let spacing: CGFloat = 12
        static let inset: CGFloat = 4
    }

    @Environment(\.mhDesignMetrics)
    private var designMetrics

    let offer: HouseAd

    var body: some View {
        HStack(alignment: .top) {
            promotion
                .buttonStyle(.plain)
            Menu {
                if let support = URL(string: "https://x.com/muhiro_12") {
                    Link("Report this ad on X", destination: support)
                }
            } label: {
                Label("Ad options", systemImage: "ellipsis.circle")
                    .labelStyle(.iconOnly)
                    .foregroundStyle(.secondary)
                    .frame(
                        minWidth: designMetrics.layout.control.minimumTouchTarget,
                        minHeight: designMetrics.layout.control.minimumTouchTarget
                    )
                    .contentShape(Rectangle())
            }
            .menuStyle(.borderlessButton)
            .tint(.primary)
            .menuIndicator(.hidden)
            .fixedSize()
        }
        .padding(.vertical, Metrics.inset)
    }

    @ViewBuilder private var promotion: some View {
        switch offer {
        case .cookle:
            if let url = URL(string: "https://apps.apple.com/app/id6483363226") {
                Link(destination: url) {
                    content(Text("View on the App Store"), systemImage: "arrow.up.right")
                }
            }
        case .incomes:
            if let url = IncomesRemoteUpdateConfiguration.appStoreURL {
                ShareLink(item: url) {
                    content(Text("Share App Store link"), systemImage: "square.and.arrow.up")
                }
            }
        }
    }

    @ViewBuilder private var artwork: some View {
        switch offer {
        case .cookle:
            Image(.cookleIcon)
                .resizable()
                .accessibilityHidden(true)
                .clipShape(RoundedRectangle(cornerRadius: Metrics.iconRadius))
        case .incomes:
            #if os(macOS)
            Image(systemName: "iphone")
                .accessibilityHidden(true)
                .font(.largeTitle)
                .foregroundStyle(.tint)
            #else
            Image(systemName: "macbook")
                .accessibilityHidden(true)
                .font(.largeTitle)
                .foregroundStyle(.tint)
            #endif
        }
    }

    @ViewBuilder private var description: some View {
        switch offer {
        case .cookle:
            Text("Save your recipes and keep a diary of what you cook.")
        case .incomes:
            #if os(macOS)
            Text("Record income and expenses on the go with Incomes for iPhone.")
            #else
            Text("Use Incomes on Mac with your favorite MCP client.")
            #endif
        }
    }

    private func content(_ action: Text, systemImage: String) -> some View {
        HStack(spacing: Metrics.spacing) {
            artwork
                .frame(width: Metrics.iconSize, height: Metrics.iconSize)
            VStack(alignment: .leading, spacing: Metrics.inset) {
                HStack {
                    Text(verbatim: offer == .cookle ? "Cookle" : "Incomes")
                        .font(.headline)
                    Text("Ad")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, Metrics.inset)
                        .overlay(RoundedRectangle(cornerRadius: Metrics.inset).stroke(.secondary))
                }
                description
                    .font(.subheadline)
                Label {
                    action
                } icon: {
                    Image(systemName: systemImage)
                        .foregroundStyle(.tint)
                }
                .font(.callout)
                .foregroundStyle(.primary)
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    List {
        Section {
            HouseAdView(offer: .cookle)
        }
        Section {
            HouseAdView(offer: .incomes)
        }
    }
}
