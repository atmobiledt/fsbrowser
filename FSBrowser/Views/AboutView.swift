import SwiftUI

struct AboutView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Text(displayName)
                        .font(.title2.weight(.semibold))
                    Text("Version \(version) (\(build))")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text(bundleIdentifier)
                        .font(.footnote.monospaced())
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                }
                .padding(.vertical, 4)
            }

            Section("What this app can see") {
                Text("FSBrowser only opens its own sandbox and folders you explicitly pick in Files. It does not read the device root, /var, /System, or other apps' data, and it does not use private frameworks.")
                labeled("Documents", "Files you import or create. Also visible in the Files app.")
                labeled("Library", "App support data, including preferences.")
                labeled("Caches", "Discardable files. iOS may delete them.")
                labeled("Temporary", "Short-lived files for this app.")
                labeled("App Bundle", "The installed app package. Always read-only.")
                labeled("From Files", "Folders you grant. Access is stored as a security-scoped bookmark and can be removed without deleting those files.")
            }

            Section("Storage") {
                Text("Free and total space come from URLResourceValues on the Documents volume: volumeAvailableCapacity and volumeTotalCapacity. If the available-capacity value is missing, the screen uses volumeAvailableCapacityForImportantUsage.")
            }
        }
        .navigationTitle("About")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Done") { dismiss() }
            }
        }
    }

    private var displayName: String {
        let display = Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
        let name = Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String
        return display ?? name ?? "FSBrowser"
    }

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
    }

    private var build: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
    }

    private var bundleIdentifier: String {
        Bundle.main.bundleIdentifier ?? "com.example.fsbrowser"
    }

    private func labeled(_ title: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.subheadline.weight(.semibold))
            Text(detail)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
    }
}
