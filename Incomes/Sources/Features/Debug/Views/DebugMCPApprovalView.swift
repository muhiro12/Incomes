import SwiftUI

struct DebugMCPApprovalView: View {
    let access: IncomesLocalMCPAccess

    var body: some View {
        NavigationStack {
            if let pending = access.approval {
                ScrollView {
                    Text(verbatim: pending.details)
                        .font(.body.monospaced())
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding()
                }
                .navigationTitle(Text(pending.title))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") {
                            access.decide(false, for: pending.id)
                        }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Allow Once") {
                            access.decide(true, for: pending.id)
                        }
                    }
                }
            }
        }
        .interactiveDismissDisabled()
    }
}
