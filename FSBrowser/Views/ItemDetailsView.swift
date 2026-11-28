import SwiftUI
import UIKit

struct ItemDetailsView: View {
    @EnvironmentObject private var appModel: AppModel
    @Environment(\.dismiss) private var dismiss

    let url: URL

    @State private var details: ItemDetails?
    @State private var errorMessage: String?
    @State private var didCopyPath = false

    var body: some View {
        Group {
            if let details {
                Form {
                    Section("General") {
                        detailRow("Name", details.name)
                        detailRow("Kind", kindText(details))
                        detailRow("Size", details.sizeDescription)
                        if details.isSymbolicLink {
                            detailRow("Alias", "Yes")
                        }
                    }
                    Section("Path") {
                        Text(details.path)
                            .font(.footnote.monospaced())
                            .textSelection(.enabled)
                        Button(didCopyPath ? "Copied" : "Copy Path") {
                            UIPasteboard.general.string = details.path
                            didCopyPath = true
                        }
                    }
                    Section("Dates") {
                        detailRow("Created", details.created.map(DateFormatting.string(for:)) ?? "Unavailable")
                        detailRow("Modified", details.modified.map(DateFormatting.string(for:)) ?? "Unavailable")
                    }
                    Section("Permissions") {
                        detailRow("POSIX", details.permissionDescription)
                    }
                    Section("Type") {
                        detailRow("Description", details.typeDescription ?? "Unknown")
                        detailRow("UTI", details.typeIdentifier ?? "Unknown")
                    }
                }
            } else if errorMessage == nil {
                ProgressView("Loading details")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ContentMessage(
                    systemImage: "exclamationmark.triangle",
                    title: "Details unavailable",
                    message: errorMessage ?? "This item could not be read."
                )
                .frame(maxHeight: .infinity)
            }
        }
        .navigationTitle("Details")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Done") { dismiss() }
            }
        }
        .task {
            await load()
        }
        .errorAlert($errorMessage)
    }

    private func detailRow(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .textSelection(.enabled)
        }
        .padding(.vertical, 2)
    }

    private func kindText(_ details: ItemDetails) -> String {
        if details.isSymbolicLink && details.isDirectory { return "Folder alias" }
        if details.isDirectory { return "Folder" }
        return details.typeDescription ?? "File"
    }

    private func load() async {
        let service = appModel.fileSystem
        let target = url
        do {
            let loaded = try await Task.detached {
                try service.details(for: target)
            }.value
            details = loaded
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

struct ContentMessage: View {
    let systemImage: String
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: systemImage)
                .font(.largeTitle)
                .foregroundStyle(.secondary)
            Text(title)
                .font(.headline)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(24)
        .frame(maxWidth: .infinity)
    }
}
