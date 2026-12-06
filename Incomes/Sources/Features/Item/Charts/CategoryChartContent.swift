import MHDesign
import SwiftUI

struct CategoryChartContent: View {
    @Environment(\.mhDesignMetrics)
    private var designMetrics

    @ScaledMetric(relativeTo: .body)
    private var minimumPanelWidth = CategoryChartMetrics.sectionHeight

    let incomeSegments: [ItemSummaryOperations.ChartSegment]
    let outgoSegments: [ItemSummaryOperations.ChartSegment]
    let incomeTotal: Decimal
    let outgoTotal: Decimal
    let incomeColorScale: [String: Color]
    let outgoColorScale: [String: Color]

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: designMetrics.spacing.section) {
                panels(minimumWidth: minimumPanelWidth)
            }
            VStack(spacing: designMetrics.spacing.section) {
                panels(minimumWidth: nil)
            }
        }
        .padding(.horizontal, designMetrics.layout.surface.insetHorizontal)
    }

    @ViewBuilder
    private func panels(minimumWidth: CGFloat?) -> some View {
        Group {
            CategoryChartPanel(
                title: "Income",
                segments: incomeSegments,
                total: incomeTotal,
                colorScale: incomeColorScale,
                fallbackColor: .accent,
                emptyStateTitle: "No Income Categories",
                emptyStateMessage: "Add income items with categories to see this chart."
            )
            CategoryChartPanel(
                title: "Outgo",
                segments: outgoSegments,
                total: outgoTotal,
                colorScale: outgoColorScale,
                fallbackColor: .red,
                emptyStateTitle: "No Outgo Categories",
                emptyStateMessage: "Add outgo items with categories to see this chart."
            )
        }
        .frame(minWidth: minimumWidth, idealWidth: minimumWidth, maxWidth: .infinity, alignment: .topLeading)
    }
}
