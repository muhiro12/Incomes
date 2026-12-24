import SwiftUI

struct MainNavigationSearchContent: View {
    private enum Constants {
        static let buttonHorizontalPadding: CGFloat = 4
        static let buttonVerticalPadding: CGFloat = 8
        static let cancellationBarBottomPadding: CGFloat = 12
        static let cancellationBarTopPadding: CGFloat = 8
    }

    @Environment(\.ledgerIdentifier)
    private var ledgerIdentifier

    @Environment(\.incomesUsesCompactWidth)
    private var usesCompactWidth

    @Binding var searchPredicateSelection: ItemPredicate?
    @Binding var searchText: String
    @Binding var appliesInitialSearchText: Bool

    let dismissSearch: (Bool) -> Void

    var body: some View {
        SearchListView(
            selection: $searchPredicateSelection,
            searchText: $searchText,
            appliesInitialSearchText: $appliesInitialSearchText,
            ledgerIdentifier: ledgerIdentifier
        )
        // The sidebar owns the navigation title. Keep route cancellation independent
        // from the system's search field dismissal.
        .safeAreaInset(edge: .top, spacing: .zero) {
            #if os(macOS)
            searchCancellationBar
            #else
            if usesCompactWidth {
                searchCancellationBar
            }
            #endif
        }
    }
}

private extension MainNavigationSearchContent {
    var searchCancellationBar: some View {
        HStack {
            if #unavailable(iOS 26.0) {
                Text("Search")
                    .font(.largeTitle.bold())
                    .accessibilityAddTraits(.isHeader)
            }

            Spacer()

            Button {
                dismissSearch(usesCompactWidth)
            } label: {
                Text("Cancel")
                    .padding(.vertical, Constants.buttonVerticalPadding)
                    .padding(.horizontal, Constants.buttonHorizontalPadding)
            }
            .accessibilityLabel(Text("Cancel Search"))
            .accessibilityHint(Text("Closes search."))
            .accessibilityAddTraits(.isButton)
        }
        .padding(.horizontal)
        .padding(.top, Constants.cancellationBarTopPadding)
        .padding(.bottom, Constants.cancellationBarBottomPadding)
        .background(.bar, ignoresSafeAreaEdges: [])
    }
}
