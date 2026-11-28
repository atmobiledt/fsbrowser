import SwiftUI

struct FolderPickerView: View {
    @EnvironmentObject private var appModel: AppModel
    @Environment(\.dismiss) private var dismiss

    let kind: TransferKind
    let item: FileItem
    let onComplete: () -> Void

    @State private var path: [DirectoryRef] = []
    @State private var folders: [FileItem] = []
    @State private var isLoading = false
    @State private var isWorking = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            Group {
                if path.isEmpty {
                    rootList
                } else {
                    folderList
                }
            }
            .navigationTitle(navigationTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    if path.isEmpty {
                        Button("Cancel") { dismiss() }
                    } else {
                        Button("Back") {
                            path.removeLast()
                            Task { await loadCurrent() }
                        }
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if current != nil {
                        Button(kind.confirmTitle) {
                            Task { await commit() }
                        }
                        .disabled(isWorking || placementProblem != nil)
                    }
                }
            }
            .interactiveDismissDisabled(isWorking)
            .overlay {
                if isWorking {
                    ProgressView(kind == .copy ? "Copying" : "Moving")
                        .padding()
                        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
            }
            .errorAlert($errorMessage)
        }
    }

    private var current: DirectoryRef? { path.last }

    private var navigationTitle: String {
        if let current { return current.title }
        return kind == .copy ? "Copy to" : "Move to"
    }

    private var placementProblem: String? {
        guard let current else { return nil }
        return appModel.fileSystem.placementProblem(for: item, inside: current.url, moving: kind == .move)
    }

    private var sandboxDestinations: [DirectoryRef] {
        let sandboxPaths = Set(appModel.sandbox.map { $0.url.standardizedFileURL.path })
        return appModel.writableDestinations().filter { sandboxPaths.contains($0.url.standardizedFileURL.path) }
    }

    private var externalDestinations: [DirectoryRef] {
        let externalPaths = Set(appModel.externalFolders.map { $0.url.standardizedFileURL.path })
        return appModel.writableDestinations().filter { externalPaths.contains($0.url.standardizedFileURL.path) }
    }

    private var rootList: some View {
        List {
            Section("Sandbox") {
                ForEach(sandboxDestinations) { destination in
                    destinationButton(destination)
                }
            }
            if !externalDestinations.isEmpty {
                Section("From Files") {
                    ForEach(externalDestinations) { destination in
                        destinationButton(destination)
                    }
                }
            }
        }
    }

    private var folderList: some View {
        List {
            if let problem = placementProblem {
                Section {
                    Text(problem)
                        .foregroundStyle(.secondary)
                }
            }
            Section {
                if folders.isEmpty && !isLoading {
                    Text("No subfolders. You can place the item here.")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(folders) { folder in
                        Button {
                            enter(DirectoryRef(url: folder.url, title: folder.name, readOnly: false))
                        } label: {
                            HStack {
                                Label(folder.name, systemImage: "folder.fill")
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.tertiary)
                            }
                        }
                        .foregroundStyle(.primary)
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .overlay {
            if isLoading && folders.isEmpty {
                ProgressView()
            }
        }
    }

    private func destinationButton(_ destination: DirectoryRef) -> some View {
        Button {
            enter(destination)
        } label: {
            HStack {
                Label(destination.title, systemImage: "folder.fill")
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
        }
        .foregroundStyle(.primary)
        .buttonStyle(.plain)
    }

    private func enter(_ directory: DirectoryRef) {
        path.append(directory)
        Task { await loadCurrent() }
    }

    private func loadCurrent() async {
        guard let current else {
            folders = []
            return
        }
        isLoading = true
        defer { isLoading = false }
        let service = appModel.fileSystem
        let url = current.url
        do {
            let listed = try await Task.detached {
                try service.listDirectory(at: url, showHidden: false)
            }.value
            folders = listed.filter(\.isDirectory).sorted {
                $0.name.localizedStandardCompare($1.name) == .orderedAscending
            }
        } catch is CancellationError {
            return
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func commit() async {
        guard let current else { return }
        isWorking = true
        defer { isWorking = false }
        let service = appModel.fileSystem
        let source = item.url
        let destination = current.url
        let operation = kind
        do {
            try await Task.detached {
                switch operation {
                case .copy:
                    try service.copy(item: source, to: destination)
                case .move:
                    try service.move(item: source, to: destination)
                }
            }.value
            onComplete()
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
