import SwiftUI

/// In-place editor for a text file.
///
/// The editor only opens for files the preview already decoded as UTF-8 text
/// and that are not truncated, so saving writes back exactly what is shown.
/// Saving goes through `FileSystemService.writeText`, which refuses the app
/// bundle and any read-only folder.
struct TextEditorView: View {
    @EnvironmentObject private var appModel: AppModel
    @Environment(\.dismiss) private var dismiss

    let url: URL
    let initialText: String
    let onSaved: () -> Void

    @State private var text: String
    @State private var isSaving = false
    @State private var errorMessage: String?

    init(url: URL, initialText: String, onSaved: @escaping () -> Void) {
        self.url = url
        self.initialText = initialText
        self.onSaved = onSaved
        _text = State(initialValue: initialText)
    }

    var body: some View {
        NavigationStack {
            TextEditor(text: $text)
                .font(.system(size: 14, design: .monospaced))
                .autocapitalization(.none)
                .disableAutocorrection(true)
                .padding(4)
                .navigationTitle(url.lastPathComponent)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { dismiss() }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") { save() }
                            .disabled(text == initialText || isSaving)
                    }
                }
                .overlay {
                    if isSaving {
                        ProgressView("Saving…")
                            .padding(12)
                            .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 12))
                    }
                }
                .errorAlert($errorMessage)
        }
    }

    private func save() {
        isSaving = true
        let service = appModel.fileSystem
        let target = url
        let newText = text
        Task {
            do {
                try await Task.detached {
                    try service.writeText(newText, to: target)
                }.value
                isSaving = false
                onSaved()
                dismiss()
            } catch {
                isSaving = false
                errorMessage = error.localizedDescription
            }
        }
    }
}
