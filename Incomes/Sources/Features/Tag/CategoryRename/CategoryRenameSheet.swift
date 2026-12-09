import Foundation
import SwiftData
import SwiftUI

struct CategoryRenameSheet: View {
    @Environment(\.ledgerIdentifier)
    private var ledgerIdentifier

    @Environment(\.dismiss)
    private var dismiss
    @Environment(\.modelContext)
    private var context
    @Environment(Tag.self)
    private var tag

    @State private var draftName: String
    @State private var errorMessage: String?
    @State private var isSaving = false
    @State private var saveTask: Task<Void, Never>?
    let didRename: (Tag) -> Void

    init(initialName: String, didRename: @escaping (Tag) -> Void) {
        self.didRename = didRename
        _draftName = .init(
            initialValue: initialName
        )
    }
}

extension CategoryRenameSheet {
    @ViewBuilder var body: some View {
        let previewResult = categoryRenamePreviewResult

        NavigationStack {
            CategoryRenameForm(
                draftName: $draftName,
                currentName: tag.displayName,
                trimmedDraftName: trimmedDraftName,
                previewResult: previewResult,
                cancel: {
                    dismiss()
                },
                save: save
            )
        }
        .disabled(isSaving)
        .interactiveDismissDisabled(isSaving)
        .onDisappear {
            saveTask?.cancel()
        }
        .messageAlert($errorMessage)
    }
}

private extension CategoryRenameSheet {
    var categoryRenamePreviewResult: Result<TagRenamePreview, TagRenameError> {
        do {
            return .success(
                try TagRenameOperations.previewReviewedCategoryRename(
                    context: context,
                    tag: tag,
                    to: draftName,
                    ledgerIdentifier: ledgerIdentifier
                )
            )
        } catch let error as TagRenameError {
            return .failure(error)
        } catch {
            return .failure(.unsupportedType)
        }
    }

    var trimmedDraftName: String {
        draftName.trimmingCharacters(
            in: .whitespacesAndNewlines
        )
    }

    func save(
        _ previewResult: Result<TagRenamePreview, TagRenameError>
    ) {
        guard isSaving == false else {
            return
        }
        isSaving = true
        saveTask = Task {
            defer {
                isSaving = false
                saveTask = nil
            }
            await saveCategory(previewResult)
        }
    }

    func saveCategory(_ previewResult: Result<TagRenamePreview, TagRenameError>) async {
        do {
            let preview = try previewResult.get()
            guard preview.normalizedTargetName != nil else {
                errorMessage = String(
                    localized: "Enter a valid category name."
                )
                return
            }
            if let validationError = preview.validationError {
                errorMessage = validationError.renameErrorMessage
                return
            }
            guard preview.isUnchanged == false else {
                errorMessage = String(
                    localized: "This name is unchanged."
                )
                return
            }

            try await IncomesMutationWorkflow.checkUpdateRequirement()
            try LedgerMutationAccess.requireEditing([ledgerIdentifier])
            try Task.checkCancellation()
            let renamed = try TagRenameOperations.renameReviewedCategoryAndSave(
                context: context,
                preview: preview,
                ledgerIdentifier: ledgerIdentifier
            )
            didRename(renamed)
            dismiss()
        } catch let error as TagRenameError {
            errorMessage = error.renameErrorMessage
        } catch is CancellationError {
            return
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

extension TagRenameError {
    var renameErrorMessage: String {
        switch self {
        case .unsupportedType,
             .uncategorizedSource:
            return String(localized: "This category can't be renamed.")
        case .invalidTarget:
            return String(localized: "Enter a valid category name.")
        case .duplicateTargetName:
            return String(localized: "A category with this name already exists.")
        case .pendingChanges:
            return String(localized: "Finish the current edit before renaming a category.")
        }
    }
}
