import SwiftUI

struct SearchInitialTextModifier: ViewModifier {
    @Binding var selectedTarget: SearchTarget
    let contentTags: [Tag]
    @Binding var predicate: ItemPredicate?
    @Binding var searchText: String
    @Binding var appliesInitialSearchText: Bool
    let applyTagFilter: (Tag) -> Void

    func body(content: Content) -> some View {
        content
            .task(id: appliesInitialSearchText ? searchText : nil) {
                applyInitialSearchTextIfNeeded()
            }
            .onChange(of: contentTags.count) {
                applyInitialSearchTextIfNeeded()
            }
    }
}

private extension SearchInitialTextModifier {
    func applyInitialSearchTextIfNeeded() {
        guard appliesInitialSearchText else {
            return
        }

        selectedTarget = .content

        guard !searchText.isEmpty else {
            appliesInitialSearchText = false
            return
        }

        guard predicate == nil else {
            appliesInitialSearchText = false
            return
        }

        let matchingTags = selectedTarget.filteredTags(
            contentTags,
            searchText: searchText
        )
        guard let matchingTag = matchingTags.first,
              matchingTags.allSatisfy({ $0.name == matchingTag.name }) else {
            return
        }

        appliesInitialSearchText = false
        applyTagFilter(matchingTag)
    }
}
