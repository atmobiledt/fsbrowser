import Foundation

/// Device volume capacity read from `URLResourceValues`.
///
/// `availableCapacity` is `volumeAvailableCapacity`. On some iOS versions that
/// value is missing, and `importantUsageCapacity` (`volumeAvailableCapacityForImportantUsage`)
/// is shown instead so the Locations screen is not blank.
struct StorageInfo: Equatable, Sendable {
    var availableCapacity: Int64?
    var importantUsageCapacity: Int64?
    var totalCapacity: Int64?

    static let empty = StorageInfo(
        availableCapacity: nil,
        importantUsageCapacity: nil,
        totalCapacity: nil
    )

    var availableForDisplay: Int64? {
        availableCapacity ?? importantUsageCapacity
    }

    var usedFraction: Double {
        guard let total = totalCapacity, total > 0, let available = availableForDisplay else {
            return 0
        }
        let used = max(Int64(0), total - available)
        return min(1, Double(used) / Double(total))
    }

    var summary: String {
        switch (availableForDisplay, totalCapacity) {
        case let (available?, total?):
            return "\(ByteFormatting.string(for: available)) free of \(ByteFormatting.string(for: total))"
        case let (available?, nil):
            return "\(ByteFormatting.string(for: available)) free"
        default:
            return "Storage details are not available."
        }
    }
}
