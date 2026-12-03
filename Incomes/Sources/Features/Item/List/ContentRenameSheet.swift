import SwiftData
import SwiftUI

struct ContentRenameSheet: View {
    @Environment(\.dismiss)
    private var dismiss
    @Environment(\.modelContext)
    private var context
    @Environment(NotificationService.self)
    private var notificationService
    @State private var name: String
    @State private var isSaving = false
    @State private var errorMessage: String?

    let request: ContentRenameOperations.Review
    let didRename: (Tag) -> Void

    init(request: ContentRenameOperations.Review, didRename: @escaping (Tag) -> Void) {
        self.request = request
        self.didRename = didRename
        _name = State(initialValue: request.source)
    }
}

extension ContentRenameSheet {
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LabeledContent("Current name", value: request.source)
                    TextField("New name", text: $name)
                }
                affectedItemsSection
            }
            .navigationTitle("Rename")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                CategoryRenameToolbarContent(
                    canSave: !request.records.isEmpty && !trimmedName.isEmpty && trimmedName != request.source,
                    cancel: { dismiss() },
                    save: save
                )
            }
            .disabled(isSaving)
            .interactiveDismissDisabled(isSaving)
            .messageAlert($errorMessage)
        }
    }

    private var affectedItemsSection: some View {
        Section {
            DisclosureGroup {
                ForEach(request.records, id: \.itemID) { record in
                    VStack(alignment: .leading) {
                        Text(record.utcDate, format: Date.FormatStyle(timeZone: .gmt).year().month().day())
                        LabeledContent("Income", value: record.income.asCurrency)
                        LabeledContent("Outgo", value: record.outgo.asCurrency)
                    }
                }
            } label: {
                LabeledContent("Affected Items") {
                    Text(request.records.count, format: .number)
                }
            }
        }
    }

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func save() {
        guard !isSaving else {
            return
        }
        let destination = trimmedName
        isSaving = true
        Task { @MainActor in
            defer {
                isSaving = false
            }
            do {
                try await IncomesMutationWorkflow.checkUpdateRequirement()
                try LedgerMutationAccess.requireEditing([request.owner])
                let renamed = try ContentRenameOperations.renameAndSave(
                    context: context,
                    review: request,
                    to: destination
                )
                didRename(renamed)
                dismiss()
                IncomesWidgetReloader.reloadAllWidgets()
                PhoneWatchBridge.shared.requestSnapshotRefresh()
                await IncomesMutationWorkflow.refreshNotificationSchedule(notificationService: notificationService)
            } catch {
                errorMessage = ErrorMessageOperations.message(from: error)
            }
        }
    }
}
