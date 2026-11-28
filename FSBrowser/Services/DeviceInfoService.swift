import Foundation
import UIKit

/// Read-only device and system information, from public APIs only.
///
/// This service never reads the filesystem outside the app sandbox and never
/// uses a private framework. Values come from `UIDevice`, `ProcessInfo`, the
/// process environment, and the app bundle.
struct DeviceInfo: Sendable {
    var deviceName: String
    var modelIdentifier: String
    var modelName: String
    var systemName: String
    var systemVersion: String
    var uptime: TimeInterval
    var physicalMemory: UInt64
    var processorCount: Int
    var activeProcessorCount: Int
    var batteryLevel: Float
    var batteryState: UIDevice.BatteryState
    var localeIdentifier: String
    var timeZoneIdentifier: String
    var appDisplayName: String
    var appVersion: String
    var appBuild: String
    var bundleIdentifier: String
}

enum DeviceInfoService {
    /// Snapshot the current device state.
    ///
    /// Call this after turning battery monitoring on, otherwise
    /// `batteryLevel` is -1 and `batteryState` is `.unknown`.
    static func current() -> DeviceInfo {
        let device = UIDevice.current
        let process = ProcessInfo.processInfo
        let identifier = modelIdentifier()
        return DeviceInfo(
            deviceName: device.name,
            modelIdentifier: identifier,
            modelName: friendlyModelName(for: identifier),
            systemName: device.systemName,
            systemVersion: device.systemVersion,
            uptime: process.systemUptime,
            physicalMemory: process.physicalMemory,
            processorCount: process.processorCount,
            activeProcessorCount: process.activeProcessorCount,
            batteryLevel: device.batteryLevel,
            batteryState: device.batteryState,
            localeIdentifier: Locale.current.identifier,
            timeZoneIdentifier: TimeZone.current.identifier,
            appDisplayName: displayName(),
            appVersion: version(),
            appBuild: build(),
            bundleIdentifier: Bundle.main.bundleIdentifier ?? "—"
        )
    }

    /// The hardware identifier from `uname`, for example `iPhone13,4`.
    /// On the simulator this is the simulated device from the environment.
    static func modelIdentifier() -> String {
        if let simulated = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"],
           !simulated.isEmpty {
            return simulated
        }
        var systemInfo = utsname()
        uname(&systemInfo)
        let machine = Mirror(reflecting: systemInfo.machine)
        var identifier = ""
        for child in machine.children {
            guard let value = child.value as? Int8, value > 0 else { continue }
            identifier.append(Character(UnicodeScalar(UInt8(value))))
        }
        return identifier.isEmpty ? "unknown" : identifier
    }

    /// A friendly model name for known identifiers, otherwise the identifier.
    static func friendlyModelName(for identifier: String) -> String {
        if let name = modelNames[identifier] {
            return name
        }
        if identifier == "x86_64" || identifier == "arm64" {
            return "iPhone Simulator"
        }
        return identifier
    }

    static func uptimeText(_ interval: TimeInterval) -> String {
        let formatter = DateComponentsFormatter()
        formatter.allowedUnits = [.day, .hour, .minute]
        formatter.unitsStyle = .abbreviated
        return formatter.string(from: interval) ?? "—"
    }

    static func batteryText(level: Float, state: UIDevice.BatteryState) -> String {
        let percent = level < 0 ? "Unknown" : "\(Int(level * 100))%"
        let stateText: String
        switch state {
        case .unknown: stateText = "Unknown"
        case .unplugged: stateText = "Not charging"
        case .charging: stateText = "Charging"
        case .full: stateText = "Fully charged"
        @unknown default: stateText = "Unknown"
        }
        return "\(percent) · \(stateText)"
    }

    private static func displayName() -> String {
        let display = Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
        let name = Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String
        return display ?? name ?? "FSBrowser"
    }

    private static func version() -> String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
    }

    private static func build() -> String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
    }

    /// Hardware identifiers to friendly names. Anything missing falls back to
    /// the raw identifier, so a new model still shows something useful.
    private static let modelNames: [String: String] = [
        "iPhone12,1": "iPhone 11",
        "iPhone12,3": "iPhone 11 Pro",
        "iPhone12,5": "iPhone 11 Pro Max",
        "iPhone12,8": "iPhone SE (2nd generation)",
        "iPhone13,1": "iPhone 12 mini",
        "iPhone13,2": "iPhone 12",
        "iPhone13,3": "iPhone 12 Pro",
        "iPhone13,4": "iPhone 12 Pro Max",
        "iPhone14,2": "iPhone 13 Pro",
        "iPhone14,3": "iPhone 13 Pro Max",
        "iPhone14,4": "iPhone 13 mini",
        "iPhone14,5": "iPhone 13",
        "iPhone14,6": "iPhone SE (3rd generation)",
        "iPhone14,7": "iPhone 14",
        "iPhone14,8": "iPhone 14 Plus",
        "iPhone15,2": "iPhone 14 Pro",
        "iPhone15,3": "iPhone 14 Pro Max",
        "iPhone15,4": "iPhone 15",
        "iPhone15,5": "iPhone 15 Plus",
        "iPhone16,1": "iPhone 15 Pro",
        "iPhone16,2": "iPhone 15 Pro Max",
        "iPhone17,1": "iPhone 16 Pro",
        "iPhone17,2": "iPhone 16 Pro Max",
        "iPhone17,3": "iPhone 16",
        "iPhone17,4": "iPhone 16 Plus",
        "iPhone17,5": "iPhone 16e",
        "iPhone18,1": "iPhone 17",
        "iPhone18,2": "iPhone 17 Pro",
        "iPhone18,3": "iPhone 17 Pro Max",
        "iPhone18,4": "iPhone Air",
        "iPad12,1": "iPad (9th generation)",
        "iPad12,2": "iPad (9th generation)",
        "iPad13,1": "iPad Air (4th generation)",
        "iPad13,2": "iPad Air (4th generation)",
        "iPad13,4": "iPad Pro (11-inch) (3rd generation)",
        "iPad13,5": "iPad Pro (11-inch) (3rd generation)",
        "iPad13,6": "iPad Pro (11-inch) (3rd generation)",
        "iPad13,7": "iPad Pro (11-inch) (3rd generation)",
        "iPad13,8": "iPad Pro (12.9-inch) (5th generation)",
        "iPad13,9": "iPad Pro (12.9-inch) (5th generation)",
        "iPad13,10": "iPad Pro (12.9-inch) (5th generation)",
        "iPad13,11": "iPad Pro (12.9-inch) (5th generation)",
        "iPad13,16": "iPad Air (5th generation)",
        "iPad13,17": "iPad Air (5th generation)",
        "iPad13,18": "iPad (10th generation)",
        "iPad13,19": "iPad (10th generation)",
        "iPad14,1": "iPad mini (6th generation)",
        "iPad14,2": "iPad mini (6th generation)",
        "iPad14,3": "iPad Pro (11-inch) (4th generation)",
        "iPad14,4": "iPad Pro (11-inch) (4th generation)",
        "iPad14,5": "iPad Pro (12.9-inch) (6th generation)",
        "iPad14,6": "iPad Pro (12.9-inch) (6th generation)",
        "iPad14,8": "iPad Air (11-inch) (M2)",
        "iPad14,9": "iPad Air (11-inch) (M2)",
        "iPad14,10": "iPad Air (13-inch) (M2)",
        "iPad14,11": "iPad Air (13-inch) (M2)",
        "iPad15,3": "iPad Air (11-inch) (M3)",
        "iPad15,4": "iPad Air (11-inch) (M3)",
        "iPad15,5": "iPad Air (13-inch) (M3)",
        "iPad15,6": "iPad Air (13-inch) (M3)",
        "iPad16,1": "iPad mini (A17 Pro)",
        "iPad16,2": "iPad mini (A17 Pro)",
        "iPad16,3": "iPad Pro (11-inch) (M4)",
        "iPad16,4": "iPad Pro (11-inch) (M4)",
        "iPad16,5": "iPad Pro (13-inch) (M4)",
        "iPad16,6": "iPad Pro (13-inch) (M4)",
        "iPod9,1": "iPod touch (7th generation)"
    ]
}
