import SwiftData
import SwiftUI

struct OrphanTagView: View {
    @Environment(\.modelContext)
    private var context
    @Environment(\.ledgerIdentifier)
    private var ledgerIdentifier

    @Environment(Tag.self)
    private var tag

    @State private var isDeleteDialogPresented = false
    @State private var errorMessage: String?
    @State private var isMutating = false

    let onDelete: () -> Void

    var body: some View {
        List {
            Section {
                LabeledContent("Display Name", value: tag.displayName)
                LabeledContent("Name", value: !tag.name.isEmpty ? tag.name : "(empty)")
                if let type = tag.type {
                    LabeledContent("Type") {
                        Text(typeTitle(type))
                    }
                }
                LabeledContent("Items") {
                    Text(0, format: .number)
                }
            } footer: {
                Text("This unused tag is no longer referenced by any items.")
            }
        }
        .confirmationDialog(
            Text("Delete"),
            isPresented: $isDeleteDialogPresented
        ) {
            Button(role: .destructive) {
                IncomesMutationWorkflow.performDataMutation(errorMessage: $errorMessage, isProcessing: $isMutating) {
                    try LedgerMutationAccess.requireEditing([ledgerIdentifier])
                    if try TagMutationOperations.deleteAndSave(context: context, tag: tag) {
                        onDelete()
                        Haptic.success.impact()
                    } else {
                        Haptic.warning.impact()
                    }
                }
            } label: {
                Text("Delete")
            }
            Button(role: .cancel) {
                // no-op
            } label: {
                Text("Cancel")
            }
        } message: {
            Text("Are you sure you want to delete this orphan tag? This action cannot be undone.")
        }
        .navigationTitle(tag.displayName)
        .messageAlert($errorMessage, title: Text("Unable to Organize Tags"))
        .toolbar {
            ToolbarItem {
                Button(role: .destructive) {
                    isDeleteDialogPresented = true
                } label: {
                    Label("Delete", systemImage: "trash")
                }
                .ledgerWriteAccess(owner: ledgerIdentifier)
            }
            ToolbarItem {
                CloseButton()
            }
            ItemCountStatusToolbarItem(count: .zero)
        }
    }
}

private extension OrphanTagView {
    func typeTitle(
        _ type: TagType
    ) -> String {
        switch type {
        case .year:
            "Year"
        case .yearMonth:
            "YearMonth"
        case .content:
            "Content"
        case .category:
            "Category"
        case .debug:
            "Debug"
        case .ledger, .defaultLedger:
            "Ledger"
        }
    }
}
