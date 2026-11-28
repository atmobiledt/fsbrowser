import Foundation
import UniformTypeIdentifiers

struct FileItem: Identifiable, Hashable, Sendable {
    var id: String { url.path }

    let url: URL
    let name: String
    let isDirectory: Bool
    let isSymbolicLink: Bool
    let size: Int64
    let created: Date?
    let modified: Date?
    let typeIdentifier: String?

    var contentType: UTType? {
        if let typeIdentifier, let type = UTType(typeIdentifier) {
            return type
        }
        let ext = url.pathExtension
        guard !ext.isEmpty else { return nil }
        return UTType(filenameExtension: ext)
    }

    var symbolName: String {
        if isSymbolicLink { return "link" }
        if isDirectory { return "folder.fill" }
        guard let contentType else { return "doc.fill" }
        if contentType.conforms(to: .image) { return "photo.fill" }
        if contentType.conforms(to: .movie) || contentType.conforms(to: .video) { return "film.fill" }
        if contentType.conforms(to: .audio) { return "waveform" }
        if contentType.conforms(to: .pdf) { return "doc.richtext.fill" }
        if contentType.conforms(to: .archive) || contentType.conforms(to: .zip) || contentType.conforms(to: .gzip) {
            return "doc.zipper"
        }
        if contentType.conforms(to: .text)
            || contentType.conforms(to: .sourceCode)
            || contentType.conforms(to: .json)
            || contentType.conforms(to: .xml)
            || contentType.conforms(to: .propertyList) {
            return "doc.text.fill"
        }
        return "doc.fill"
    }

    var subtitle: String {
        let when = modified.map(DateFormatting.string(for:)) ?? "Unknown date"
        if isSymbolicLink && isDirectory {
            return "Alias · \(when)"
        }
        if isDirectory {
            return "Folder · \(when)"
        }
        return "\(ByteFormatting.string(for: size)) · \(when)"
    }
}

struct ItemDetails: Sendable {
    var name: String
    var path: String
    var isDirectory: Bool
    var isSymbolicLink: Bool
    var size: Int64
    var created: Date?
    var modified: Date?
    var posixPermissions: Int?
    var typeIdentifier: String?
    var typeDescription: String?

    var sizeDescription: String {
        if isDirectory { return "Folder" }
        return ByteFormatting.string(for: size)
    }

    var permissionDescription: String {
        guard let posixPermissions else { return "Unavailable" }
        return POSIXPermissions.describe(posixPermissions)
    }
}

struct PreviewPayload: Sendable {
    var data: Data
    var totalSize: Int64
    var truncated: Bool
    var typeIdentifier: String?
}

enum PreviewLimits {
    /// Text and hex views only load a prefix so a huge file cannot exhaust memory.
    static let text = 256 * 1024
    static let image = 20 * 1024 * 1024
}
