import SwiftData
import SwiftUI

struct OrphanTagNavigationView: View {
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
            OrphanTagListView(
                selection: $selectedTagID,
                onCleanupAll: clearSelection,
                ledgerIdentifier: ledgerIdentifier
            )
        } detail: {
            if let selectedTag {
                OrphanTagView(
                    onDelete: clearSelection
                )
                .environment(selectedTag)
            } else {
                ContentUnavailableView(
                    "Select an Orphan Tag",
                    systemImage: "tag",
                    description: Text("Choose an unused tag from the sidebar to review and clean up.")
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

private extension OrphanTagNavigationView {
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

    func clearSelection() {
        selectedTagID = nil
    }
}

#Preview(traits: .modifier(IncomesSampleData())) {
    OrphanTagNavigationView()
}
