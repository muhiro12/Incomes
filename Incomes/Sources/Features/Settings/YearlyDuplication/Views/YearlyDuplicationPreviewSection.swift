import SwiftUI

struct YearlyDuplicationPreviewSection: View {
    let plan: YearlyItemDuplicationPlan

    var body: some View {
        Section("Preview") {
            LabeledContent("Groups") {
                Text(plan.groups.count, format: .number)
            }
            LabeledContent("Items") {
                Text(plan.entries.count, format: .number)
            }
            if plan.skippedDuplicateCount > .zero {
                LabeledContent("Skipped duplicates") {
                    Text(plan.skippedDuplicateCount, format: .number)
                }
            }
        }
    }
}
