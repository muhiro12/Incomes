import SwiftUI

struct ZoomableChartSection<Preview: View, Detail: View>: View {
    @Namespace private var transitionNamespace
    @State private var isDetailPresented = false

    private let title: LocalizedStringKey
    private let transitionID: String
    private let allowsExpansion: Bool
    private let preview: () -> Preview
    private let detail: () -> Detail

    var body: some View {
        if allowsExpansion {
            Button {
                isDetailPresented = true
            } label: {
                VStack(alignment: .trailing, spacing: .zero) {
                    ChartExpansionIndicator()
                        .padding(.horizontal, ChartExpansionIndicatorMetrics.outerPadding)
                        .padding(.top, ChartExpansionIndicatorMetrics.outerPadding)
                    preview()
                        .matchedTransitionSource(
                            id: transitionID,
                            in: transitionNamespace
                        )
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(title))
            .accessibilityHint(Text("Open expanded chart"))
            #if os(macOS)
            .sheet(isPresented: $isDetailPresented) { expandedChart.incomesSheetPresentation(sizing: .page) }
            #else
            .fullScreenCover(isPresented: $isDetailPresented) { expandedChart }
            #endif
        } else {
            preview()
        }
    }

    private var expandedChart: some View {
        ZoomableChartDetailPresentation(
            title: title,
            transitionID: transitionID,
            transitionNamespace: transitionNamespace,
            detail: detail
        )
    }

    init(
        title: LocalizedStringKey,
        transitionID: String,
        allowsExpansion: Bool = true,
        @ViewBuilder preview: @escaping () -> Preview,
        @ViewBuilder detail: @escaping () -> Detail
    ) {
        self.title = title
        self.transitionID = transitionID
        self.allowsExpansion = allowsExpansion
        self.preview = preview
        self.detail = detail
    }
}
