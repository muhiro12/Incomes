import MHDesign
import SwiftUI

@available(iOS 26.0, macOS 26.0, *)
struct ItemFormRecognizedTextSection: View {
    @Environment(\.mhDesignMetrics)
    private var designMetrics

    @Binding var recognizedText: String

    let isRecognizedTextEmpty: Bool

    var body: some View {
        Section {
            ItemFormRecognizedTextEditor(
                recognizedText: $recognizedText,
                isRecognizedTextEmpty: isRecognizedTextEmpty
            )
            .listRowInsets(rowInsets)
        } header: {
            Text("Recognized Text")
        } footer: {
            Text("AI drafts this item on your device. It can make mistakes, so review the draft before saving.")
        }
    }
}

@available(iOS 26.0, macOS 26.0, *)
private extension ItemFormRecognizedTextSection {
    var rowInsets: EdgeInsets {
        .init(
            top: designMetrics.layout.surface.compactInsetVertical,
            leading: designMetrics.layout.surface.compactInsetHorizontal,
            bottom: designMetrics.layout.surface.compactInsetVertical,
            trailing: designMetrics.layout.surface.compactInsetHorizontal
        )
    }
}
