import SwiftData
import SwiftUI

struct DuplicateTagNavigationView: View {
    @Environment(\.ledgerIdentifier)
    private var ledgerIdentifier

    @Environment(\.modelContext)
    private var context
    @Environment(\.incomesUsesCompactWidth)
    private var usesCompactWidth

    @State private var splitPresentation: IncomesSplitNavigationPresentation = .init()
    @State private var selectedTagID: Tag.ID?

    var body: some View {
        NavigationSplitView(
            columnVisibility: $splitPresentation.columnVisibility,
            preferredCompactColumn: preferredCompactColumnBinding
        ) {
            DuplicateTagListView(
                selection: $selectedTagID,
                ledgerIdentifier: ledgerIdentifier
            )
        } detail: {
            if let selectedTag {
                DuplicateTagView(selectedTag)
            } else {
                ContentUnavailableView(
                    "Select a Duplicate Tag",
                    systemImage: "tag",
                    description: Text("Choose a duplicate tag from the sidebar to review and resolve it.")
                )
            }
        }
        .onChange(of: selectedTagID, initial: true) {
            if selectedTagID == nil {
                splitPresentation.revealSelectionSource()
            } else {
                splitPresentation.revealDetail()
            }
        }
    }
}

private extension DuplicateTagNavigationView {
    var selectedTag: Tag? {
        guard let selectedTagID else {
            return nil
        }
        return try? TagQueryOperations.getByPersistentID(
            context: context,
            persistentID: selectedTagID
        )
    }

    var preferredCompactColumnBinding: Binding<NavigationSplitViewColumn> {
        .init(
            get: {
                splitPresentation.preferredCompactColumn
            },
            set: { preferredCompactColumn in
                splitPresentation.preferredCompactColumn = preferredCompactColumn

                guard usesCompactWidth else {
                    return
                }

                if preferredCompactColumn == .sidebar {
                    selectedTagID = nil
                }
            }
        )
    }
}

#Preview(traits: .modifier(IncomesDuplicateTagSampleData())) {
    DuplicateTagNavigationView()
}
