import SwiftUI
import UniformTypeIdentifiers

struct DirectoryBrowserView: View {
    @EnvironmentObject private var appModel: AppModel

    let directory: DirectoryRef

    @State private var items: [FileItem] = []
    @State private var isLoading = false
    @State private var canModify: Bool
    @State private var searchText = ""
    @State private var sortKey: SortKey = .name
    @State private var ascending = true
    @State private var showHidden = false
    @State private var nameDraft = ""
    @State private var activeDialog: ActiveDialog?
    @State private var detailsItem: FileItem?
    @State private var transfer: TransferRequest?
    @State private var shareRequest: ShareRequest?
    @State private var showImporter = false

    init(directory: DirectoryRef) {
        self.directory = directory
        _canModify = State(initialValue: !directory.readOnly)
    }

    var body: some View {
        List {
            if visibleItems.isEmpty && !isLoading {
                Section {
                    Text(emptyMessage)
                        .foregroundStyle(.secondary)
                }
            } else {
                Section {
                    ForEach(visibleItems) { item in
                        row(item)
                    }
                } header: {
                    Text(summaryLine)
                }
            }
        }
        .navigationTitle(directory.title)
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $searchText, prompt: "Search this folder")
        .refreshable {
            await reload()
        }
        .task(id: showHidden) {
            await reload()
        }
        .overlay {
            if isLoading && items.isEmpty {
                ProgressView("Loading")
            }
        }
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                sortMenu
            }
            if canModify {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        nameDraft = ""
                        activeDialog = .newFolder
                    } label: {
                        Image(systemName: "folder.badge.plus")
                    }
                    .accessibilityLabel("New Folder")
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        showImporter = true
                    } label: {
                        Image(systemName: "square.and.arrow.down")
                    }
                    .accessibilityLabel("Import")
                }
            }
        }
        .fileImporter(
            isPresented: $showImporter,
            allowedContentTypes: [.item],
            allowsMultipleSelection: true
        ) { result in
            handleImport(result)
        }
        .sheet(item: $detailsItem) { item in
            NavigationStack {
                ItemDetailsView(url: item.url)
            }
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
        .sheet(item: $transfer) { request in
            FolderPickerView(kind: request.kind, item: request.item) {
                transfer = nil
                Task { await reload() }
            }
        }
        .sheet(item: $shareRequest) { request in
            ShareSheet(items: [request.url])
                .ignoresSafeArea()
        }
        .alert(
            dialogTitle,
            isPresented: dialogPresented,
            presenting: activeDialog
        ) { dialog in
            dialogActions(dialog)
        } message: { dialog in
            dialogMessage(dialog)
        }
    }

    private var visibleItems: [FileItem] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let filtered: [FileItem]
        if query.isEmpty {
            filtered = items
        } else {
            filtered = items.filter { $0.name.localizedCaseInsensitiveContains(query) }
        }
        return filtered.sorted(by: isOrderedBefore)
    }

    private var emptyMessage: String {
        if !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return "No items match this search."
        }
        return "This folder is empty."
    }

    private var summaryLine: String {
        let count = visibleItems.count
        let noun = count == 1 ? "item" : "items"
        if canModify {
            return "\(count) \(noun)"
        }
        return "\(count) \(noun) · Read-only"
    }

    private var sortMenu: some View {
        Menu {
            Picker("Sort By", selection: $sortKey) {
                ForEach(SortKey.allCases) { key in
                    Text(key.title).tag(key)
                }
            }
            Picker("Order", selection: $ascending) {
                Text("Ascending").tag(true)
                Text("Descending").tag(false)
            }
            Toggle("Show Hidden Files", isOn: $showHidden)
        } label: {
            Image(systemName: "arrow.up.arrow.down")
        }
        .accessibilityLabel("Sort and filter")
    }

    private func row(_ item: FileItem) -> some View {
        NavigationLink(value: route(for: item)) {
            FileRow(item: item)
        }
        .contextMenu {
            Button {
                detailsItem = item
            } label: {
                Label("Details", systemImage: "info.circle")
            }
            Button {
                shareRequest = ShareRequest(url: item.url)
            } label: {
                Label("Share", systemImage: "square.and.arrow.up")
            }
            Button {
                transfer = TransferRequest(kind: .copy, item: item)
            } label: {
                Label("Copy to…", systemImage: "doc.on.doc")
            }
            if canModify {
                Button {
                    nameDraft = item.name
                    activeDialog = .rename(item)
                } label: {
                    Label("Rename", systemImage: "pencil")
                }
                Button {
                    duplicate(item)
                } label: {
                    Label("Duplicate", systemImage: "doc.on.doc")
                }
                Button {
                    transfer = TransferRequest(kind: .move, item: item)
                } label: {
                    Label("Move to…", systemImage: "folder")
                }
                Button(role: .destructive) {
                    activeDialog = .delete(item)
                } label: {
                    Label("Delete", systemImage: "trash")
                }
            }
        }
        .swipeActions {
            if canModify {
                Button(role: .destructive) {
                    activeDialog = .delete(item)
                } label: {
                    Label("Delete", systemImage: "trash")
                }
            }
        }
    }

    private func route(for item: FileItem) -> BrowseRoute {
        if item.isDirectory {
            return .directory(DirectoryRef(url: item.url, title: item.name, readOnly: !canModify))
        }
        return .preview(item.url)
    }

    private func isOrderedBefore(_ lhs: FileItem, _ rhs: FileItem) -> Bool {
        if lhs.isDirectory != rhs.isDirectory {
            return lhs.isDirectory && !rhs.isDirectory
        }
        let comparison: ComparisonResult
        switch sortKey {
        case .name:
            comparison = lhs.name.localizedStandardCompare(rhs.name)
        case .size:
            if lhs.size == rhs.size {
                comparison = lhs.name.localizedStandardCompare(rhs.name)
            } else {
                comparison = lhs.size < rhs.size ? .orderedAscending : .orderedDescending
            }
        case .date:
            let left = lhs.modified ?? .distantPast
            let right = rhs.modified ?? .distantPast
            if left == right {
                comparison = lhs.name.localizedStandardCompare(rhs.name)
            } else {
                comparison = left < right ? .orderedAscending : .orderedDescending
            }
        }
        if comparison == .orderedSame { return false }
        let before = comparison == .orderedAscending
        return ascending ? before : !before
    }

    private var dialogPresented: Binding<Bool> {
        Binding(
            get: { activeDialog != nil },
            set: { isPresented in
                if !isPresented {
                    activeDialog = nil
                }
            }
        )
    }

    private var dialogTitle: String {
        switch activeDialog {
        case .newFolder: return "New Folder"
        case .rename: return "Rename"
        case .delete(let item): return "Delete \(item.name)?"
        case .error: return "Can't Complete That"
        case nil: return " "
        }
    }

    @ViewBuilder
    private func dialogActions(_ dialog: ActiveDialog) -> some View {
        switch dialog {
        case .newFolder:
            TextField("Folder name", text: $nameDraft)
            Button("Create") {
                let name = nameDraft
                Task { await createFolder(named: name) }
            }
            Button("Cancel", role: .cancel) {}
        case .rename(let item):
            TextField("Name", text: $nameDraft)
            Button("Rename") {
                let name = nameDraft
                let target = item
                Task { await rename(target, to: name) }
            }
            Button("Cancel", role: .cancel) {}
        case .delete(let item):
            Button("Delete", role: .destructive) {
                Task { await delete(item) }
            }
            Button("Cancel", role: .cancel) {}
        case .error:
            Button("OK", role: .cancel) {}
        }
    }

    private func dialogMessage(_ dialog: ActiveDialog) -> Text {
        switch dialog {
        case .newFolder:
            return Text("The folder is created in this directory.")
        case .rename(let item):
            return Text("Rename \"\(item.name)\".")
        case .delete(let item):
            if item.isDirectory {
                return Text("This removes the folder and everything inside it. This cannot be undone.")
            }
            return Text("This removes the file. This cannot be undone.")
        case .error(let message):
            return Text(message)
        }
    }

    private func reload() async {
        isLoading = true
        let service = appModel.fileSystem
        let url = directory.url
        let hidden = showHidden
        if directory.readOnly {
            canModify = false
        } else {
            canModify = service.isWritableDirectory(url)
        }
        do {
            let listed = try await Task.detached {
                try service.listDirectory(at: url, showHidden: hidden)
            }.value
            if Task.isCancelled { return }
            items = listed
            isLoading = false
        } catch is CancellationError {
            return
        } catch {
            if Task.isCancelled || error.isUserCancellation { return }
            isLoading = false
            activeDialog = .error(error.localizedDescription)
        }
    }

    private func createFolder(named name: String) async {
        let service = appModel.fileSystem
        let parent = directory.url
        do {
            try await Task.detached {
                try service.createDirectory(named: name, in: parent)
            }.value
            await reload()
        } catch {
            activeDialog = .error(error.localizedDescription)
        }
    }

    private func rename(_ item: FileItem, to name: String) async {
        let service = appModel.fileSystem
        let url = item.url
        do {
            try await Task.detached {
                try service.rename(item: url, to: name)
            }.value
            await reload()
        } catch {
            activeDialog = .error(error.localizedDescription)
        }
    }

    private func delete(_ item: FileItem) async {
        let service = appModel.fileSystem
        let url = item.url
        do {
            try await Task.detached {
                try service.delete(item: url)
            }.value
            await reload()
        } catch {
            activeDialog = .error(error.localizedDescription)
        }
    }

    private func duplicate(_ item: FileItem) {
        let service = appModel.fileSystem
        let url = item.url
        Task {
            do {
                try await Task.detached {
                    try service.duplicate(item: url)
                }.value
                await reload()
            } catch {
                activeDialog = .error(error.localizedDescription)
            }
        }
    }

    private func handleImport(_ result: Result<[URL], Error>) {
        switch result {
        case .failure(let error):
            if !error.isUserCancellation {
                activeDialog = .error(error.localizedDescription)
            }
        case .success(let urls):
            // Start access before this callback returns. The picker stops guaranteeing
            // the URLs as soon as the handler exits unless access has been started.
            let started = urls.filter { $0.startAccessingSecurityScopedResource() }
            let service = appModel.fileSystem
            let parent = directory.url
            Task {
                defer {
                    for url in started {
                        url.stopAccessingSecurityScopedResource()
                    }
                }
                do {
                    try await Task.detached {
                        try service.importFiles(urls, to: parent)
                    }.value
                    await reload()
                } catch {
                    activeDialog = .error(error.localizedDescription)
                }
            }
        }
    }
}

private enum ActiveDialog: Identifiable {
    case newFolder
    case rename(FileItem)
    case delete(FileItem)
    case error(String)

    var id: String {
        switch self {
        case .newFolder:
            return "new-folder"
        case .rename(let item):
            return "rename:\(item.id)"
        case .delete(let item):
            return "delete:\(item.id)"
        case .error(let message):
            return "error:\(message)"
        }
    }
}
