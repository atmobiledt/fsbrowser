import Foundation
import UniformTypeIdentifiers

enum FileOpError: LocalizedError, Equatable {
    case readOnlyLocation
    case invalidName
    case alreadyExists(String)
    case failed(String)

    var errorDescription: String? {
        switch self {
        case .readOnlyLocation:
            return "This folder is read-only. The app bundle cannot be changed, and some Files locations only allow reading."
        case .invalidName:
            return "Use a name that is not empty, not \".\" or \"..\", does not contain / or :, and is at most 255 bytes."
        case .alreadyExists(let name):
            return "An item named \"\(name)\" already exists."
        case .failed(let message):
            return message
        }
    }
}

/// Sandbox file operations. Every call balances security-scoped access around the work.
///
/// The app never reads `/`, `/var`, or `/System` on its own. Roots are the sandbox
/// directories plus folders the user granted from Files.
final class FileSystemService: @unchecked Sendable {
    private let bookmarks: BookmarkStore

    init(bookmarks: BookmarkStore) {
        self.bookmarks = bookmarks
    }

    func sandboxLocations() -> [SandboxLocation] {
        let fileManager = FileManager.default
        var locations: [SandboxLocation] = []

        if let documents = fileManager.urls(for: .documentDirectory, in: .userDomainMask).first {
            locations.append(
                SandboxLocation(
                    id: "documents",
                    name: "Documents",
                    detail: "Visible in the Files app",
                    systemImage: "doc.fill",
                    url: documents,
                    readOnly: false
                )
            )
        }
        if let library = fileManager.urls(for: .libraryDirectory, in: .userDomainMask).first {
            locations.append(
                SandboxLocation(
                    id: "library",
                    name: "Library",
                    detail: "Preferences and support files",
                    systemImage: "books.vertical.fill",
                    url: library,
                    readOnly: false
                )
            )
        }
        if let caches = fileManager.urls(for: .cachesDirectory, in: .userDomainMask).first {
            locations.append(
                SandboxLocation(
                    id: "caches",
                    name: "Caches",
                    detail: "Files the system may remove",
                    systemImage: "arrow.clockwise.circle.fill",
                    url: caches,
                    readOnly: false
                )
            )
        }
        locations.append(
            SandboxLocation(
                id: "temporary",
                name: "Temporary",
                detail: "Scratch space for this app",
                systemImage: "clock.fill",
                url: fileManager.temporaryDirectory,
                readOnly: false
            )
        )
        locations.append(
            SandboxLocation(
                id: "bundle",
                name: "App Bundle",
                detail: "Read-only copy of the installed app",
                systemImage: "shippingbox.fill",
                url: Bundle.main.bundleURL,
                readOnly: true
            )
        )
        return locations
    }

    func storageInfo() -> StorageInfo {
        let probe = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
        let keys: Set<URLResourceKey> = [
            .volumeAvailableCapacityKey,
            .volumeTotalCapacityKey,
            .volumeAvailableCapacityForImportantUsageKey
        ]
        guard let values = try? probe.resourceValues(forKeys: keys) else {
            return .empty
        }
        let available = values.volumeAvailableCapacity.map { Int64($0) }
        let total = values.volumeTotalCapacity.map { Int64($0) }
        return StorageInfo(
            availableCapacity: available,
            importantUsageCapacity: values.volumeAvailableCapacityForImportantUsage,
            totalCapacity: total
        )
    }

    func listDirectory(at url: URL, showHidden: Bool) throws -> [FileItem] {
        try withAccess(to: [url]) {
            let keys: Set<URLResourceKey> = [
                .isDirectoryKey,
                .isSymbolicLinkKey,
                .fileSizeKey,
                .creationDateKey,
                .contentModificationDateKey,
                .typeIdentifierKey,
                .localizedNameKey,
                .nameKey,
                .isHiddenKey
            ]
            var options: FileManager.DirectoryEnumerationOptions = []
            if !showHidden {
                options.insert(.skipsHiddenFiles)
            }
            let contents = try FileManager.default.contentsOfDirectory(
                at: url,
                includingPropertiesForKeys: Array(keys),
                options: options
            )
            return contents.map { itemURL in
                self.makeItem(at: itemURL, keys: keys)
            }
        }
    }

    func isWritableDirectory(_ url: URL) -> Bool {
        if isInsideAppBundle(url) { return false }
        return (try? withAccess(to: [url]) {
            FileManager.default.isWritableFile(atPath: url.path)
        }) ?? false
    }

    func createDirectory(named name: String, in parent: URL) throws {
        let trimmed = try validatedName(name)
        try rejectBundle(parent)
        try withAccess(to: [parent]) {
            guard FileManager.default.isWritableFile(atPath: parent.path) else {
                throw FileOpError.readOnlyLocation
            }
            let destination = parent.appendingPathComponent(trimmed, isDirectory: true)
            if FileManager.default.fileExists(atPath: destination.path) {
                throw FileOpError.alreadyExists(trimmed)
            }
            try FileManager.default.createDirectory(at: destination, withIntermediateDirectories: false)
        }
    }

    func rename(item: URL, to newName: String) throws {
        let trimmed = try validatedName(newName)
        let parent = item.deletingLastPathComponent()
        try rejectBundle(parent)
        try withAccess(to: [item, parent]) {
            guard FileManager.default.isWritableFile(atPath: parent.path) else {
                throw FileOpError.readOnlyLocation
            }
            let destination = parent.appendingPathComponent(trimmed)
            let fileManager = FileManager.default
            if destination.standardizedFileURL.path == item.standardizedFileURL.path {
                return
            }
            let caseOnly = destination.path.compare(item.path, options: [.caseInsensitive]) == .orderedSame
            if !caseOnly && fileManager.fileExists(atPath: destination.path) {
                throw FileOpError.alreadyExists(trimmed)
            }
            if caseOnly {
                let temporary = parent.appendingPathComponent(".rename-\(UUID().uuidString)")
                try fileManager.moveItem(at: item, to: temporary)
                do {
                    try fileManager.moveItem(at: temporary, to: destination)
                } catch {
                    try? fileManager.moveItem(at: temporary, to: item)
                    throw error
                }
            } else {
                try fileManager.moveItem(at: item, to: destination)
            }
        }
    }

    func delete(item: URL) throws {
        let parent = item.deletingLastPathComponent()
        try rejectBundle(item)
        try rejectBundle(parent)
        try withAccess(to: [item, parent]) {
            guard FileManager.default.isWritableFile(atPath: parent.path) else {
                throw FileOpError.readOnlyLocation
            }
            try FileManager.default.removeItem(at: item)
        }
    }

    func duplicate(item: URL) throws {
        let parent = item.deletingLastPathComponent()
        try rejectBundle(parent)
        try withAccess(to: [item, parent]) {
            guard FileManager.default.isWritableFile(atPath: parent.path) else {
                throw FileOpError.readOnlyLocation
            }
            let destination = duplicateURL(for: item, in: parent)
            try FileManager.default.copyItem(at: item, to: destination)
        }
    }

    func copy(item: URL, to directory: URL) throws {
        try rejectBundle(directory)
        try withAccess(to: [item, directory]) {
            try assertCanPlace(item: item, inside: directory, moving: false)
            guard FileManager.default.isWritableFile(atPath: directory.path) else {
                throw FileOpError.readOnlyLocation
            }
            let destination = uniqueChildURL(in: directory, preferredName: item.lastPathComponent)
            try FileManager.default.copyItem(at: item, to: destination)
        }
    }

    func move(item: URL, to directory: URL) throws {
        let parent = item.deletingLastPathComponent()
        try rejectBundle(parent)
        try rejectBundle(directory)
        try withAccess(to: [item, parent, directory]) {
            try assertCanPlace(item: item, inside: directory, moving: true)
            guard FileManager.default.isWritableFile(atPath: parent.path),
                  FileManager.default.isWritableFile(atPath: directory.path) else {
                throw FileOpError.readOnlyLocation
            }
            if parent.standardizedFileURL.path == directory.standardizedFileURL.path {
                throw FileOpError.failed("That item is already in this folder.")
            }
            let destination = directory.appendingPathComponent(item.lastPathComponent)
            if FileManager.default.fileExists(atPath: destination.path) {
                throw FileOpError.alreadyExists(item.lastPathComponent)
            }
            try FileManager.default.moveItem(at: item, to: destination)
        }
    }

    func importFiles(_ sources: [URL], to directory: URL) throws {
        guard !sources.isEmpty else { return }
        try rejectBundle(directory)
        var failures: [String] = []
        for source in sources {
            do {
                try withAccess(to: [source, directory]) {
                    guard FileManager.default.isWritableFile(atPath: directory.path) else {
                        throw FileOpError.readOnlyLocation
                    }
                    let destination = uniqueChildURL(in: directory, preferredName: source.lastPathComponent)
                    try FileManager.default.copyItem(at: source, to: destination)
                }
            } catch {
                failures.append("\(source.lastPathComponent): \(error.localizedDescription)")
            }
        }
        if !failures.isEmpty {
            throw FileOpError.failed(failures.joined(separator: "\n"))
        }
    }

    func details(for url: URL) throws -> ItemDetails {
        try withAccess(to: [url]) {
            let keys: Set<URLResourceKey> = [
                .nameKey,
                .isDirectoryKey,
                .isSymbolicLinkKey,
                .fileSizeKey,
                .totalFileSizeKey,
                .creationDateKey,
                .contentModificationDateKey,
                .typeIdentifierKey,
                .localizedTypeDescriptionKey
            ]
            let values = try url.resourceValues(forKeys: keys)
            // filePosixPermissionsKey is not part of the iOS URLResourceKey set.
            // FileManager's POSIX attribute is the supported way to read the mode.
            let attributes = try? FileManager.default.attributesOfItem(atPath: url.path)
            let permissions = (attributes?[.posixPermissions] as? NSNumber)?.intValue
            let typeIdentifier = values.typeIdentifier
            let type = typeIdentifier.flatMap { UTType($0) }
            let byteCount = values.totalFileSize ?? values.fileSize ?? 0
            return ItemDetails(
                name: values.name ?? url.lastPathComponent,
                path: url.path,
                isDirectory: values.isDirectory ?? false,
                isSymbolicLink: values.isSymbolicLink ?? false,
                size: Int64(byteCount),
                created: values.creationDate,
                modified: values.contentModificationDate,
                posixPermissions: permissions,
                typeIdentifier: typeIdentifier,
                typeDescription: values.localizedTypeDescription ?? type?.localizedDescription
            )
        }
    }

    func readPreviewData(at url: URL, maxBytes: Int) throws -> PreviewPayload {
        try withAccess(to: [url]) {
            let values = try url.resourceValues(forKeys: [
                .fileSizeKey,
                .typeIdentifierKey,
                .isDirectoryKey
            ])
            if values.isDirectory == true {
                throw FileOpError.failed("Open a file to preview it.")
            }
            let total = Int64(values.fileSize ?? 0)
            let handle = try FileHandle(forReadingFrom: url)
            let limit = max(0, maxBytes)
            let data = try handle.read(upToCount: limit) ?? Data()
            // FileHandle closes when it is released. Avoid close(), whose throws
            // behavior changed across SDKs.
            let truncated: Bool
            if total > 0 {
                truncated = total > Int64(data.count)
            } else {
                truncated = limit > 0 && data.count == limit
            }
            return PreviewPayload(
                data: data,
                totalSize: total > 0 ? total : Int64(data.count),
                truncated: truncated,
                typeIdentifier: values.typeIdentifier
            )
        }
    }

    /// Total size of the files inside a folder, calculated on this device.
    /// Symbolic links are skipped so shared targets are not counted twice.
    /// The work runs off the main thread and can be cancelled.
    func folderSize(at url: URL) async throws -> Int64 {
        try await Task.detached(priority: .utility) {
            try self.withAccess(to: [url]) {
                try self.folderSizeSync(at: url)
            }
        }.value
    }

    /// Replace a text file with edited UTF-8 text. Refuses the app bundle
    /// and any folder that is not writable, like every other write here.
    func writeText(_ text: String, to url: URL) throws {
        try rejectBundle(url)
        try withAccess(to: [url]) {
            guard FileManager.default.isWritableFile(atPath: url.deletingLastPathComponent().path) else {
                throw FileOpError.readOnlyLocation
            }
            guard let data = text.data(using: .utf8) else {
                throw FileOpError.failed("The edited text could not be encoded as UTF-8.")
            }
            try data.write(to: url, options: [.atomic])
        }
    }

    private func folderSizeSync(at url: URL) throws -> Int64 {
        let fileManager = FileManager.default
        let keys: Set<URLResourceKey> = [
            .isDirectoryKey,
            .isSymbolicLinkKey,
            .totalFileAllocatedSizeKey,
            .fileSizeKey
        ]
        guard let enumerator = fileManager.enumerator(
            at: url,
            includingPropertiesForKeys: Array(keys),
            options: [],
            errorHandler: { _, _ in true }
        ) else {
            return 0
        }
        var total: Int64 = 0
        for case let item as URL in enumerator {
            if Task.isCancelled {
                throw CancellationError()
            }
            let values = try? item.resourceValues(forKeys: keys)
            if values?.isSymbolicLink == true { continue }
            if values?.isDirectory == true { continue }
            let size = values?.totalFileAllocatedSize ?? values?.fileSize ?? 0
            total += Int64(size)
        }
        return total
    }

    func placementProblem(for item: FileItem, inside directory: URL, moving: Bool) -> String? {
        do {
            try withAccess(to: [item.url, directory]) {
                try assertCanPlace(item: item.url, inside: directory, moving: moving)
            }
            return nil
        } catch {
            return error.localizedDescription
        }
    }

    private func makeItem(at url: URL, keys: Set<URLResourceKey>) -> FileItem {
        let values = try? url.resourceValues(forKeys: keys)
        let isDirectory = values?.isDirectory ?? false
        let isLink = values?.isSymbolicLink ?? false
        let reportedSize = Int64(values?.fileSize ?? 0)
        let name = values?.localizedName ?? values?.name ?? url.lastPathComponent
        return FileItem(
            url: url,
            name: name,
            isDirectory: isDirectory,
            isSymbolicLink: isLink,
            size: isDirectory && !isLink ? 0 : reportedSize,
            created: values?.creationDate,
            modified: values?.contentModificationDate,
            typeIdentifier: values?.typeIdentifier
        )
    }

    private func withAccess<T>(to urls: [URL], _ body: () throws -> T) throws -> T {
        bookmarks.ensureAccess(covering: urls)
        var started: [URL] = []
        for url in urls where url.startAccessingSecurityScopedResource() {
            started.append(url)
        }
        defer {
            for url in started.reversed() {
                url.stopAccessingSecurityScopedResource()
            }
        }
        return try body()
    }

    private func validatedName(_ name: String) throws -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty || trimmed == "." || trimmed == ".." {
            throw FileOpError.invalidName
        }
        if trimmed.contains("/") || trimmed.contains(":") {
            throw FileOpError.invalidName
        }
        if trimmed.utf8.count > 255 {
            throw FileOpError.invalidName
        }
        return trimmed
    }

    private func rejectBundle(_ url: URL) throws {
        if isInsideAppBundle(url) {
            throw FileOpError.readOnlyLocation
        }
    }

    private func isInsideAppBundle(_ url: URL) -> Bool {
        let bundlePath = Bundle.main.bundleURL.standardizedFileURL.path
        let path = url.standardizedFileURL.path
        return path == bundlePath || path.hasPrefix(bundlePath + "/")
    }

    private func assertCanPlace(item: URL, inside directory: URL, moving: Bool) throws {
        let fileManager = FileManager.default
        var isDirectory: ObjCBool = false
        let exists = fileManager.fileExists(atPath: item.path, isDirectory: &isDirectory)
        let itemPath = item.standardizedFileURL.path
        let destinationPath = directory.standardizedFileURL.path
        if exists, isDirectory.boolValue {
            if destinationPath == itemPath || destinationPath.hasPrefix(itemPath + "/") {
                let verb = moving ? "move" : "copy"
                throw FileOpError.failed("Choose a folder that is not inside the folder you are trying to \(verb).")
            }
        }
        if moving && item.deletingLastPathComponent().standardizedFileURL.path == destinationPath {
            throw FileOpError.failed("That item is already in this folder.")
        }
    }

    private func duplicateURL(for item: URL, in directory: URL) -> URL {
        let stem = item.deletingPathExtension().lastPathComponent
        let ext = item.pathExtension
        func name(suffix: String) -> String {
            if ext.isEmpty { return stem + suffix }
            return stem + suffix + "." + ext
        }
        var candidate = directory.appendingPathComponent(name(suffix: " copy"))
        var index = 2
        while FileManager.default.fileExists(atPath: candidate.path) && index < 10_000 {
            candidate = directory.appendingPathComponent(name(suffix: " copy \(index)"))
            index += 1
        }
        return candidate
    }

    private func uniqueChildURL(in directory: URL, preferredName: String) -> URL {
        let fileName = preferredName.isEmpty ? "Imported File" : preferredName
        let nsName = fileName as NSString
        let ext = nsName.pathExtension
        let stem = nsName.deletingPathExtension
        func candidate(_ number: Int) -> URL {
            let name: String
            if number == 0 {
                name = fileName
            } else if ext.isEmpty {
                name = "\(stem) \(number + 1)"
            } else {
                name = "\(stem) \(number + 1).\(ext)"
            }
            return directory.appendingPathComponent(name)
        }
        var number = 0
        var url = candidate(number)
        while FileManager.default.fileExists(atPath: url.path) && number < 10_000 {
            number += 1
            url = candidate(number)
        }
        return url
    }
}
