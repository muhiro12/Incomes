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
    @State private var destination: ContentRenameOperations.Destination?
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
                if let destination, destination.name == trimmedName, destination.itemCount > 0 {
                    mergeSection(destination)
                }
                affectedItemsSection
            }
            .navigationTitle("Rename")
            .incomesInlineNavigationTitle()
            .toolbar {
                CategoryRenameToolbarContent(
                    canSave: !request.records.isEmpty && destination?.name == trimmedName,
                    cancel: { dismiss() },
                    save: save
                )
            }
            .onChange(of: trimmedName, initial: true, loadDestination)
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

    private func mergeSection(_ destination: ContentRenameOperations.Destination) -> some View {
        Section {
            LabeledContent(request.source) {
                Text(request.records.count, format: .number)
            }
            LabeledContent(destination.name) {
                Text(destination.itemCount, format: .number)
            }
            LabeledContent("Total") {
                Text(request.records.count + destination.itemCount, format: .number)
            }
        } header: {
            Text("Merge Content")
        } footer: {
            Text(
                "After saving, items in both groups will appear under “\(destination.name)”. Each item stays separate."
            )
        }
    }

    private func loadDestination() {
        guard !trimmedName.isEmpty, trimmedName != request.source else {
            destination = nil
            return
        }
        do {
            destination = try .init(context: context, named: trimmedName, owner: request.owner)
        } catch {
            destination = nil
            errorMessage = ErrorMessageOperations.message(from: error)
        }
    }

    private func save() {
        guard !isSaving, let destination, destination.name == trimmedName else {
            return
        }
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
                #if os(iOS)
                PhoneWatchBridge.shared.requestSnapshotRefresh()
                #endif
                await IncomesMutationWorkflow.refreshNotificationSchedule(notificationService: notificationService)
            } catch {
                loadDestination()
                errorMessage = ErrorMessageOperations.message(from: error)
            }
        }
    }
}
