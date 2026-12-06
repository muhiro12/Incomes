import SwiftUI

struct SearchContentFilterSection: View {
    let tags: [Tag]
    let applyFilter: (Tag) -> Void

    var body: some View {
        Section("Filter") {
            if tags.isEmpty {
                SearchEmptyStateContent()
            } else {
                let groups = Dictionary(grouping: tags, by: \.name)
                ForEach(groups.keys.sorted(), id: \.self) { name in
                    if let group = groups[name], let tag = group.first {
                        SearchTagFilterRow(tag: tag, equivalentTags: group, applyFilter: applyFilter)
                    }
                }
            }
        }
    }
}
