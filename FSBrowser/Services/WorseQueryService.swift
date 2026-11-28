import Foundation

/// Runtime helper for detecting a usable App Group and calling worse_query.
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

    /// Probe App Group and attempt a real worse_query call on a known path.
    func probe() -> (hasGroup: Bool, detail: String) {
        guard let group = detectAppGroup() else {
            return (false, "No usable App Group found. Re-sign with SideStore / AltStore.")
        }

        let url = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)
        let path = url?.path ?? "(no path)"

        // Test path that should exist on iOS 26/27
        // Bridging header imports NSString* as String in Swift.
        let testPath = "/var/mobile/Containers/Data/Application"
        let handle = worse_query(testPath, group, true, false)

        if handle >= 0 {
            worse_query_release(handle)
            return (true, "Ready\nGroup: \(group)\nContainer: \(path)\nworse_query succeeded (handle \(handle))")
        } else {
            return (true, "Group OK: \(group)\nContainer: \(path)\nworse_query failed with code \(handle)")
        }
    }
}
