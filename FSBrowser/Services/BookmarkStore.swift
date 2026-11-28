import Foundation

struct StoredBookmark: Codable, Equatable, Sendable {
    let id: UUID
    var displayName: String
    var bookmarkData: Data
}

struct BookmarkRestoreResult: Sendable {
    var folders: [ExternalFolder]
    var warnings: [String]
}

/// Persists folders the user granted from the Files app.
///
/// iOS security-scoped bookmarks do not use the macOS-only `.withSecurityScope`
/// option. A URL from the document picker already carries the scope; `bookmarkData`
/// keeps it, and `startAccessingSecurityScopedResource()` turns it back on.
final class BookmarkStore: @unchecked Sendable {
    private let defaultsKey = "fsbrowser.externalFolderBookmarks.v1"
    private let lock = NSLock()
    private var accessed: [UUID: URL] = [:]
    private var startedIDs: Set<UUID> = []

    func restore() -> BookmarkRestoreResult {
        let stored = read()
        var folders: [ExternalFolder] = []
        var warnings: [String] = []
        var updated = stored
        var changed = false

        for (index, item) in stored.enumerated() {
            do {
                let resolved = try resolve(item.bookmarkData)
                if let refreshed = resolved.refreshed {
                    updated[index] = StoredBookmark(
                        id: item.id,
                        displayName: item.displayName,
                        bookmarkData: refreshed
                    )
                    changed = true
                }
                let started = beginAccess(id: item.id, url: resolved.url)
                if !started {
                    warnings.append("\(item.displayName) could not be opened. Remove it and add it again from Files.")
                }
                folders.append(ExternalFolder(id: item.id, name: item.displayName, url: resolved.url))
            } catch {
                warnings.append("\(item.displayName): \(error.localizedDescription)")
            }
        }

        if changed {
            write(updated)
        }
        return BookmarkRestoreResult(folders: folders, warnings: warnings)
    }

    func add(url: URL) throws {
        let started = url.startAccessingSecurityScopedResource()
        defer {
            if started {
                url.stopAccessingSecurityScopedResource()
            }
        }

        var isDirectory: ObjCBool = false
        let exists = FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory)
        guard exists, isDirectory.boolValue else {
            throw FileOpError.failed("Choose a folder from Files.")
        }

        let data = try url.bookmarkData(
            options: [],
            includingResourceValuesForKeys: nil,
            relativeTo: nil
        )
        let resolved = try resolve(data)
        let name = displayName(for: resolved.url, fallback: url.lastPathComponent)

        var stored = read()
        if let index = stored.firstIndex(where: { item in
            guard let existing = try? resolve(item.bookmarkData).url else { return false }
            return existing.standardizedFileURL.path == resolved.url.standardizedFileURL.path
        }) {
            let existing = stored[index]
            stored[index] = StoredBookmark(id: existing.id, displayName: name, bookmarkData: data)
        } else {
            stored.append(StoredBookmark(id: UUID(), displayName: name, bookmarkData: data))
        }
        write(stored)
        _ = restore()
    }

    func remove(id: UUID) {
        var stored = read()
        stored.removeAll { $0.id == id }
        write(stored)

        lock.lock()
        let url = accessed.removeValue(forKey: id)
        let didStart = startedIDs.remove(id) != nil
        lock.unlock()
        if didStart, let url {
            url.stopAccessingSecurityScopedResource()
        }
    }

    /// Starts access for any remembered root that contains `urls`, if it is not already started.
    func ensureAccess(covering urls: [URL]) {
        let stored = read()
        for item in stored {
            guard accessedURL(for: item.id) == nil else { continue }
            guard let resolved = try? resolve(item.bookmarkData).url else { continue }
            let rootPath = resolved.standardizedFileURL.path
            let covers = urls.contains { candidate in
                let path = candidate.standardizedFileURL.path
                return path == rootPath || path.hasPrefix(rootPath + "/")
            }
            if covers {
                _ = beginAccess(id: item.id, url: resolved)
            }
        }
    }

    private func accessedURL(for id: UUID) -> URL? {
        lock.lock()
        defer { lock.unlock() }
        return accessed[id]
    }

    @discardableResult
    private func beginAccess(id: UUID, url: URL) -> Bool {
        lock.lock()
        let already = startedIDs.contains(id) && accessed[id]?.path == url.path
        lock.unlock()
        if already { return true }

        let started = url.startAccessingSecurityScopedResource()
        guard started else { return false }

        lock.lock()
        let previous = accessed[id]
        let previousStarted = startedIDs.contains(id)
        accessed[id] = url
        startedIDs.insert(id)
        lock.unlock()

        if previousStarted, let previous, previous.path != url.path {
            previous.stopAccessingSecurityScopedResource()
        }
        return true
    }

    private func displayName(for url: URL, fallback: String) -> String {
        let values = try? url.resourceValues(forKeys: [.localizedNameKey])
        let localized = values?.localizedName?.trimmingCharacters(in: .whitespacesAndNewlines)
        if let localized, !localized.isEmpty { return localized }
        let name = fallback.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? "Folder" : name
    }

    private func resolve(_ data: Data) throws -> (url: URL, refreshed: Data?) {
        var isStale = false
        let url = try URL(
            resolvingBookmarkData: data,
            options: [],
            relativeTo: nil,
            bookmarkDataIsStale: &isStale
        )
        guard isStale else { return (url, nil) }
        let started = url.startAccessingSecurityScopedResource()
        defer {
            if started {
                url.stopAccessingSecurityScopedResource()
            }
        }
        let refreshed = try? url.bookmarkData(
            options: [],
            includingResourceValuesForKeys: nil,
            relativeTo: nil
        )
        return (url, refreshed)
    }

    private func read() -> [StoredBookmark] {
        lock.lock()
        defer { lock.unlock() }
        guard let data = UserDefaults.standard.data(forKey: defaultsKey) else { return [] }
        return (try? JSONDecoder().decode([StoredBookmark].self, from: data)) ?? []
    }

    private func write(_ bookmarks: [StoredBookmark]) {
        lock.lock()
        defer { lock.unlock() }
        if let data = try? JSONEncoder().encode(bookmarks) {
            UserDefaults.standard.set(data, forKey: defaultsKey)
        }
    }
}
