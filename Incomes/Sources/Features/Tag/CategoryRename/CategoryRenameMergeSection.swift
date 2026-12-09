import SwiftUI

struct CategoryRenameMergeSection: View {
    let sourceName: String
    let destinationName: String
    let sourceCount: Int
    let destinationCount: Int

    var body: some View {
        let name = destinationName
        Section {
            LabeledContent(sourceName) {
                Text(sourceCount, format: .number)
            }
            LabeledContent(name) {
                Text(destinationCount, format: .number)
            }
            LabeledContent("Total") {
                Text(sourceCount + destinationCount, format: .number)
            }
        } header: {
            Text("Merge Categories")
        } footer: {
            Text(
                "After saving, items in both groups will appear under “\(name)”. Each item stays separate."
            )
        }
    }
}
