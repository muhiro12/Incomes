import SwiftUI

struct ZoomableChartDetailPresentation<Detail: View>: View {
    let title: LocalizedStringKey
    let transitionID: String
    let transitionNamespace: Namespace.ID
    let detail: () -> Detail

    var body: some View {
        NavigationStack {
            detail()
                .navigationTitle(title)
                .incomesInlineNavigationTitle()
                .toolbar {
                    ToolbarItem {
                        CloseButton()
                    }
                }
        }
        #if os(iOS)
        .navigationTransition(
            .zoom(
                sourceID: transitionID,
                in: transitionNamespace
            )
        )
        #endif
    }

    init(
        title: LocalizedStringKey,
        transitionID: String,
        transitionNamespace: Namespace.ID,
        @ViewBuilder detail: @escaping () -> Detail
    ) {
        self.title = title
        self.transitionID = transitionID
        self.transitionNamespace = transitionNamespace
        self.detail = detail
    }
}
