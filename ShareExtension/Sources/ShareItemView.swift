import IncomesLibrary
import SwiftUI
import WidgetKit

struct ShareItemView: View {
    private enum Phase: Equatable {
        case preparing, preview, editing, failed(String)
    }

    private enum Limits {
        static let cornerRadius: CGFloat = 12
        static let sourceMinimumHeight: CGFloat = 180
    }

    let provider: NSItemProvider?
    let attributedText: String?
    let cancel: () -> Void
    let complete: () -> Void

    @State private var source = ""
    @State private var phase = Phase.preparing
    @State private var draft = SharedItemDraft()
    @State private var session: ShareItemSaveOperations.Session?
    @State private var saveTask: Task<Void, Never>?
    @State private var isSaving = false
    @State private var didCommit = false
    @State private var errorMessage = ""

    var body: some View {
        NavigationStack {
            content
                .disabled(isSaving)
                .navigationTitle(phase == .editing ? Text("Item") : Text("New Item"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { toolbar }
                .overlay {
                    if isSaving {
                        ProgressView()
                            .padding()
                            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: Limits.cornerRadius))
                    }
                }
                .alert(
                    "Error",
                    isPresented: Binding(
                        get: { !errorMessage.isEmpty },
                        set: { if !$0 { errorMessage = "" } }
                    )
                ) {
                    Button("OK", role: .cancel) { errorMessage = "" }
                } message: {
                    Text(verbatim: errorMessage)
                }
        }
        .task(id: phase) {
            if phase == .preparing {
                await prepareDraft()
            }
        }
        .onDisappear { saveTask?.cancel() }
    }

    @ViewBuilder private var content: some View {
        switch phase {
        case .preparing:
            ProgressView("Preparing Item…")
        case .preview:
            ShareItemPreview(
                draft: draft,
                source: source,
                availableLedgers: session?.ledgers ?? [],
                ledgerIdentifier: $draft.ledgerIdentifier
            ) {
                phase = .editing
            }
        case .editing:
            ShareItemEditor(draft: $draft, source: source, availableLedgers: session?.ledgers ?? [])
        case let .failed(message):
            recoveryForm(message: message)
        }
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button("Cancel", action: cancel)
                .disabled(isSaving || didCommit)
        }
        if phase == .preview || phase == .editing {
            ToolbarItem(placement: .confirmationAction) {
                Button("Create", action: save)
                    .disabled(isSaving || didCommit || session == nil || draft.input?.isValid != true)
                    .accessibilityIdentifier("SharedItemCreate")
            }
        }
    }

    private func recoveryForm(message: String) -> some View {
        Form {
            Section {
                Text(verbatim: message)
                Button("Try Again") {
                    phase = .preparing
                }
                .accessibilityIdentifier("SharedItemInfer")
                if session != nil {
                    Button("Enter Manually") {
                        if draft.content.isEmpty {
                            draft.content = source
                        }
                        phase = .editing
                    }
                    .disabled(source.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .accessibilityIdentifier("SharedItemManual")
                }
            }
            Section("Source Text") {
                TextEditor(text: $source)
                    .frame(minHeight: Limits.sourceMinimumHeight)
                    .accessibilityIdentifier("SharedItemSource")
            }
        }
    }
}

private extension ShareItemView {
    func prepareDraft() async {
        do {
            let text = source.isEmpty
                ? try await ShareItemTextInput.receive(provider: provider, attributedText: attributedText)
                : try ShareItemTextInput.validated(source)
            try Task.checkCancellation()
            source = text
            session = try ShareItemSaveOperations.session()
            if let selected = draft.ledgerIdentifier, session?.ledgers.contains(where: { $0.id == selected }) != true {
                draft.ledgerIdentifier = nil
            }
            if #available(iOS 26.0, *) {
                let inferred = try await ItemFoundationModelInferenceOperations.inferForm(
                    text: text, locale: .current, currentDate: .now
                )
                try Task.checkCancellation()
                draft.apply(inferred.formUpdate)
                phase = .preview
            } else {
                draft.content = source
                draft.hasUnspecifiedDate = true
                draft.hasUnspecifiedAmount = true
                phase = .editing
            }
        } catch {
            guard !Task.isCancelled else {
                return
            }
            phase = .failed(error.localizedDescription)
        }
    }

    func save() {
        guard !isSaving, !didCommit, let input = draft.input, let session else {
            return
        }
        isSaving = true
        saveTask = Task {
            do {
                try input.validate()
                _ = try await ShareItemSaveOperations.create(input: input, session: session)
                didCommit = true
                WidgetCenter.shared.reloadAllTimelines()
                complete()
            } catch is CancellationError {
                isSaving = false
            } catch {
                isSaving = false
                errorMessage = error.localizedDescription
                if let renewed = try? ShareItemSaveOperations.session() {
                    self.session = renewed
                    if !renewed.ledgers.contains(where: { $0.id == draft.ledgerIdentifier }) {
                        draft.ledgerIdentifier = nil
                    }
                }
            }
        }
    }
}
