import SwiftUI

struct CloseButtonLabel: View {
    var body: some View {
        Label {
            Text("Close")
        } icon: {
            icon
        }
        #if os(macOS)
        .labelStyle(.titleOnly)
        #else
        .labelStyle(.iconOnly)
        #endif
    }

    @ViewBuilder private var icon: some View {
        if #available(iOS 26.0, macOS 26.0, *) {
            Image(systemName: "xmark")
                .accessibilityHidden(true)
        } else {
            Image(systemName: "xmark.circle.fill")
                .foregroundStyle(
                    Color.secondary,
                    FillShapeStyle.fill
                )
                .font(.title2)
                .accessibilityHidden(true)
        }
    }
}
