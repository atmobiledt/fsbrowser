import Foundation

/// Runtime helper for detecting a usable App Group and (later) calling worse_query.
///
/// worse_query only works when the running app has a valid App Group entitlement.
/// SideStore / AltStore often assign a different group ID than the one declared
/// in the project, so we probe at runtime.
final class WorseQueryService {
    static let shared = WorseQueryService()

    private init() {}

    /// Candidate group identifiers to try. Add your own if you know the exact one.
    private let candidates: [String] = [
        "group.com.example.fsbrowser",
        "group.com.example.fsbrowser.shared"
        // SideStore / AltStore may inject additional groups; we also try any
        // group that `containerURL` accepts.
    ]

    /// Returns the first App Group identifier that the system accepts, or nil.
    func detectAppGroup() -> String? {
        for group in candidates {
            if FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group) != nil {
                return group
            }
        }
        return nil
    }

    /// Human-readable status for the UI.
    func statusText() -> String {
        if let group = detectAppGroup() {
            return "App Group: \(group)"
        }
        return "No App Group — worse_query cannot run"
    }

    /// Quick probe: try to obtain a container URL and report success.
    /// Full worse_query call requires the Objective-C source to be linked.
    func probe() -> (hasGroup: Bool, detail: String) {
        if let group = detectAppGroup() {
            let url = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)
            let path = url?.path ?? "(no path)"
            return (true, "Group \(group)\nContainer: \(path)")
        }
        return (false, "No usable App Group found. Re-sign with a tool that preserves the entitlement (SideStore / AltStore).")
    }
}
