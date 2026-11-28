import SwiftUI

@MainActor
final class AppModel: ObservableObject {
    let bookmarks: BookmarkStore
    let fileSystem: FileSystemService

    @Published var storage: StorageInfo = .empty
    @Published var sandbox: [SandboxLocation] = []
    @Published var externalFolders: [ExternalFolder] = []
    @Published var bookmarkWarning: String?

    init() {
        let store = BookmarkStore()
        bookmarks = store
        fileSystem = FileSystemService(bookmarks: store)
        sandbox = fileSystem.sandboxLocations()
    }

    func refresh() {
        sandbox = fileSystem.sandboxLocations()
        storage = fileSystem.storageInfo()
        let restored = bookmarks.restore()
        externalFolders = restored.folders
        bookmarkWarning = restored.warnings.isEmpty ? nil : restored.warnings.joined(separator: "\n")
    }

    func addExternalFolder(url: URL) throws {
        try bookmarks.add(url: url)
        refresh()
    }

    func removeExternalFolder(id: UUID) {
        bookmarks.remove(id: id)
        refresh()
    }

    func writableDestinations() -> [DirectoryRef] {
        let sandboxDestinations = sandbox.filter { !$0.readOnly }.map { location in
            DirectoryRef(url: location.url, title: location.name, readOnly: false)
        }
        let external = externalFolders.map { folder in
            DirectoryRef(url: folder.url, title: folder.name, readOnly: false)
        }
        return sandboxDestinations + external
    }
}
