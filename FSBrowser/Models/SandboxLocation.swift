import Foundation

/// A root the app is allowed to open without an extra Files grant.
struct SandboxLocation: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let detail: String
    let systemImage: String
    let url: URL
    let readOnly: Bool
}

/// A folder the user picked in Files, restored from a security-scoped bookmark.
struct ExternalFolder: Identifiable, Hashable, Sendable {
    let id: UUID
    let name: String
    let url: URL
}
