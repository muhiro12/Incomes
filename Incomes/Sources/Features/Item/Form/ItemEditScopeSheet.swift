import SwiftData
import SwiftUI

struct ItemEditScopeSheet: View {
    @Environment(\.dismiss)
    private var dismiss
    @Environment(\.modelContext)
    private var context
    @State private var scope = ItemMutationScope.thisItem
    @State private var review: ItemEditScopeReview?
    @State private var errorMessage: String?

    let item: Item
    let onSave: (ItemEditScopeReview) -> Void

    var body: some View {
        NavigationStack {
            Form {
                scopePicker
                if let review, review.scope == scope {
                    affectedItemsSection(review)
                }
            }
            .navigationTitle("Scope")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", systemImage: "xmark") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", systemImage: "checkmark") {
                        if let review, review.scope == scope {
                            onSave(review)
                        }
                    }
                    .disabled(review?.scope != scope)
                }
            }
            .onChange(of: scope, initial: true, loadReview)
            .messageAlert($errorMessage)
        }
    }

    private var scopePicker: some View {
        Picker("Scope", selection: $scope) {
            ForEach(ItemMutationScope.balanceProjectionScopes, id: \.self) { scope in
                Text(scope.balanceProjectionScopeTitle).tag(scope)
            }
        }
        .pickerStyle(.inline)
    }

    private func affectedItemsSection(_ review: ItemEditScopeReview) -> some View {
        Section {
            LabeledContent("Affected Items") {
                Text(review.records.count, format: .number)
            }
            if scope == .thisItem, let record = review.records.first {
                Text(record.utcDate, format: Date.FormatStyle(timeZone: .gmt).year().month().day())
            } else {
                ItemEditCoverageRows(coverage: review.coverage)
            }
        }
    }

    private func loadReview() {
        do {
            review = try ItemEditScopeReview(context: context, item: item, scope: scope)
        } catch {
            review = nil
            errorMessage = ErrorMessageOperations.message(from: error)
        }
    }
}
