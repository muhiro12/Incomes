import SwiftUI

struct DebugValueRow: View {
    let title: LocalizedStringKey
    let value: String

    var body: some View {
        LabeledContent(title, value: value)
    }
}
