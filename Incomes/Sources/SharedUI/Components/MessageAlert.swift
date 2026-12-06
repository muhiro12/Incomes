import SwiftUI

private struct MessageAlert: ViewModifier {
    let title: Text
    @Binding var message: String?

    func body(content: Content) -> some View {
        content.alert(
            title,
            isPresented: .init(
                get: {
                    message != nil
                },
                set: { isPresented in
                    if !isPresented {
                        message = nil
                    }
                }
            )
        ) {
            Button("OK", role: .cancel) {
                message = nil
            }
        } message: {
            Text(message ?? "")
        }
    }
}

extension View {
    func messageAlert(_ message: Binding<String?>, title: Text = Text("Error")) -> some View {
        modifier(MessageAlert(title: title, message: message))
    }
}
