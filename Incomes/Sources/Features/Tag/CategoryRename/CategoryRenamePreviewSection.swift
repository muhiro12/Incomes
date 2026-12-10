import SwiftUI

struct CategoryRenamePreviewSection: View {
    let currentName: String
    let trimmedDraftName: String
    let previewResult: Result<TagRenamePreview, TagRenameError>

    @ViewBuilder var body: some View {
        Section {
            CategoryRenamePreviewRow(
                title: "Current name",
                value: currentName
            )

            CategoryRenamePreviewRow(
                title: "New name",
                value: preview?.normalizedTargetName ?? trimmedDraftName
            )
            if let preview {
                LabeledContent("Affected items") {
                    Text(preview.affectedItemCount, format: .number)
                }
            }
        } header: {
            Text("Preview")
        } footer: {
            if let error = validationError {
                Label {
                    Text(error.renameErrorMessage)
                } icon: {
                    Image(systemName: "exclamationmark.circle.fill")
                        .accessibilityHidden(true)
                }
                .foregroundStyle(.red)
                .accessibilityLabel(Text("Error: \(error.renameErrorMessage)"))
            } else if preview?.isUnchanged == true {
                Text("This name is unchanged.")
            }
        }
        if let preview, preview.isMerge, let name = preview.normalizedTargetName {
            CategoryRenameMergeSection(
                sourceName: currentName,
                destinationName: name,
                sourceCount: preview.affectedItemCount,
                destinationCount: preview.destinationItemCount
            )
        }
    }

    private var preview: TagRenamePreview? {
        try? previewResult.get()
    }

    private var validationError: TagRenameError? {
        switch previewResult {
        case let .success(preview):
            preview.validationError
        case let .failure(error):
            error
        }
    }
}
