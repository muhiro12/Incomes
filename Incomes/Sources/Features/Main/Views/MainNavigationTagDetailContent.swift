import SwiftData
import SwiftUI

struct MainNavigationTagDetailContent {
    @Environment(\.ledgerIdentifier)
    private var ledgerIdentifier

    @Environment(MainNavigationRouter.self)
    private var router

    @Environment(\.modelContext)
    private var context
    @State private var lastContentName: String?

    @Query private var tags: [Tag]

    private let selectedTagID: Tag.ID

    private var hasItems: Bool {
        guard let tag = tags.first else {
            return false
        }
        return !TagQueryOperations.items(for: tag, ledgerIdentifier: ledgerIdentifier).isEmpty
    }

    init(selectedTagID: Tag.ID) {
        self.selectedTagID = selectedTagID
        _tags = .init(.tags(.idIs(selectedTagID)))
    }
}

extension MainNavigationTagDetailContent: View {
    var body: some View {
        Group {
            if let tag = tags.first {
                ItemListGroup()
                    .environment(tag)
            } else {
                MainNavigationSelectMonthContent()
            }
        }
        .onChange(of: tags.first?.name, initial: true) {
            if let tag = tags.first, tag.type == .content {
                lastContentName = tag.name
            }
        }
        .onChange(of: hasItems, initial: true) {
            guard !hasItems,
                  router.selectedTag?.persistentModelID == selectedTagID else {
                return
            }
            if let name = lastContentName,
               let replacement = try? TagQueryOperations.getByName(
                context: context, name: name, type: .content, ledgerIdentifier: ledgerIdentifier
               ) {
                router.selectedTag = replacement
                return
            }
            router.selectYearTagID(router.yearTagID)
        }
    }
}
