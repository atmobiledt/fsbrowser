import Foundation

struct DirectoryRef: Hashable, Identifiable, Sendable {
    var id: String { url.path }
    let url: URL
    let title: String
    let readOnly: Bool
}

enum BrowseRoute: Hashable {
    case directory(DirectoryRef)
    case preview(URL)
    case device
}

enum SortKey: String, CaseIterable, Identifiable {
    case name
    case size
    case date

    var id: String { rawValue }

    var title: String {
        switch self {
        case .name: return "Name"
        case .size: return "Size"
        case .date: return "Date Modified"
        }
    }
}

enum TransferKind: String, Identifiable {
    case copy
    case move

    var id: String { rawValue }

    var title: String {
        switch self {
        case .copy: return "Copy"
        case .move: return "Move"
        }
    }

    var confirmTitle: String {
        switch self {
        case .copy: return "Copy Here"
        case .move: return "Move Here"
        }
    }
}

struct TransferRequest: Identifiable {
    let id = UUID()
    let kind: TransferKind
    let item: FileItem
}

struct ShareRequest: Identifiable {
    let id = UUID()
    let url: URL
}
