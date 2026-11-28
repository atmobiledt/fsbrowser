import SwiftUI

extension View {
    /// Presents `message` and clears it when the alert is dismissed.
    func errorAlert(_ message: Binding<String?>) -> some View {
        alert(
            "Can't Complete That",
            isPresented: Binding(
                get: { message.wrappedValue != nil },
                set: { isPresented in
                    if !isPresented {
                        message.wrappedValue = nil
                    }
                }
            )
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(message.wrappedValue ?? "")
        }
    }
}
