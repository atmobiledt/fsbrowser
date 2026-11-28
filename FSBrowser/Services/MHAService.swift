import Foundation

/// Swift interface to the MobileHouseArrest / MHA-C2 algorithm ported from 3105.
///
/// Requires:
/// - Bundle ID exactly `com.apple.mobile.MobileHouseArrest`
/// - Enterprise certificate signing (SideStore / AltStore will not work)
final class MHAService {
    static let shared = MHAService()

    private init() {}

    var isAvailable: Bool {
        MCMBridgeAvailable()
    }

    /// Enumerate container identifiers for a given class.
    /// Common classes: 2 = app data, 7 = app group, 13 = MobileGestalt, etc.
    func enumerate(class cls: UInt64, limit: Int = 200) -> (ids: [String], error: String?) {
        var err: NSString? = nil
        let result = MCMEnumerateIdentifiersForClass(cls, UInt(limit), &err)
        let ids = (result as [String]? ) ?? []
        return (ids, err as String?)
    }

    /// Get the container path for an identifier (does not necessarily activate write access).
    func path(for identifier: String, class cls: UInt64, isGroup: Bool) -> (path: String?, error: String?) {
        var err: NSString? = nil
        let path = MCMContainerPathForIdentifier(cls, identifier, isGroup, &err)
        return (path, err as String?)
    }

    /// Activate a container (obtain sandbox extension so the path becomes usable).
    func activate(identifier: String, class cls: UInt64, isGroup: Bool) -> (path: String?, error: String?) {
        var err: NSString? = nil
        let path = MCMActivateContainerPath(cls, identifier, isGroup, &err)
        return (path, err as String?)
    }

    /// Human-readable status for the Device screen.
    func statusText() -> String {
        if isAvailable {
            return "MHA-C2 ready (bundle must be MobileHouseArrest)"
        }
        return "MHA bridge unavailable on this OS"
    }
}
