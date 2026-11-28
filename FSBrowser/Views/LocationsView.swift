import SwiftUI
import UniformTypeIdentifiers

struct LocationsView: View {
    @EnvironmentObject private var appModel: AppModel
    @State private var showAbout = false
    @State private var showFolderImporter = false
    @State private var errorMessage: String?
    @State private var folderPendingRemoval: ExternalFolder?
    @State private var confirmRemoval = false

    var body: some View {
        List {
            Section {
                StorageCard(info: appModel.storage)
                    .listRowInsets(EdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16))
            }

            Section("Device") {
                NavigationLink(value: BrowseRoute.device) {
                    LocationRow(
                        title: "Device",
                        detail: deviceDetail,
                        systemImage: "iphone",
                        tint: .indigo,
                        readOnly: false
                    )
                }
            }

            Section("On this iPhone") {
                ForEach(appModel.sandbox) { location in
                    NavigationLink(value: BrowseRoute.directory(directoryRef(for: location))) {
                        LocationRow(
                            title: location.name,
                            detail: location.detail,
                            systemImage: location.systemImage,
                            tint: tint(for: location.id),
                            readOnly: location.readOnly
                        )
                    }
                }
            }

            Section {
                if appModel.externalFolders.isEmpty {
                    Text("Add a folder from the Files app to browse it here. Access is saved with a security-scoped bookmark.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(appModel.externalFolders) { folder in
                        NavigationLink(value: BrowseRoute.directory(
                            DirectoryRef(url: folder.url, title: folder.name, readOnly: false)
                        )) {
                            LocationRow(
                                title: folder.name,
                                detail: "Granted from Files",
                                systemImage: "folder.fill",
                                tint: .green,
                                readOnly: false
                            )
                        }
                        .swipeActions {
                            Button(role: .destructive) {
                                folderPendingRemoval = folder
                                confirmRemoval = true
                            } label: {
                                Label("Remove", systemImage: "minus.circle")
                            }
                        }
                    }
                }
            } header: {
                Text("From the Files app")
            } footer: {
                if let warning = appModel.bookmarkWarning {
                    Text(warning)
                }
            }

            Section {
                Button {
                    showFolderImporter = true
                } label: {
                    Label("Add Folder from Files", systemImage: "folder.badge.plus")
                }
            }
        }
        .navigationTitle("Locations")
        .navigationDestination(for: BrowseRoute.self) { route in
            switch route {
            case .directory(let directory):
                DirectoryBrowserView(directory: directory)
            case .preview(let url):
                FilePreviewView(url: url)
            case .device:
                DeviceInfoView()
            }
        }
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button {
                    showAbout = true
                } label: {
                    Image(systemName: "info.circle")
                }
                .accessibilityLabel("About")
            }
        }
        .sheet(isPresented: $showAbout) {
            AboutView()
        }
        .fileImporter(
            isPresented: $showFolderImporter,
            allowedContentTypes: [.folder],
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case .success(let urls):
                if let url = urls.first {
                    addFolder(url)
                }
            case .failure(let error):
                errorMessage = error.localizedDescription
            }
        }
        .errorAlert($errorMessage)
        .confirmationDialog(
            "Remove Access",
            isPresented: $confirmRemoval,
            titleVisibility: .visible
        ) {
            Button("Remove", role: .destructive) {
                if let folder = folderPendingRemoval {
                    appModel.removeExternalFolder(folder)
                }
                folderPendingRemoval = nil
            }
            Button("Cancel", role: .cancel) {
                folderPendingRemoval = nil
            }
        } message: {
            Text("The folder stays where it is. FSBrowser will just stop opening it until you add it again.")
        }
        .onAppear {
            appModel.refresh()
        }
    }

    private func tint(for locationId: String) -> Color {
        switch locationId {
        case "documents": return .blue
        case "library": return .purple
        case "caches": return .orange
        case "temporary": return .cyan
        case "bundle": return .gray
        default: return .accentColor
        }
    }

    private var deviceDetail: String {
        let info = DeviceInfoService.current()
        return "\(info.modelName) · \(info.systemName) \(info.systemVersion)"
    }

    private func directoryRef(for location: SandboxLocation) -> DirectoryRef {
        DirectoryRef(url: location.url, title: location.name, readOnly: location.readOnly)
    }

    private func addFolder(_ url: URL) {
        do {
            try appModel.addExternalFolder(url: url)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

private struct StorageCard: View {
    let info: StorageInfo

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: "internaldrive")
                    .foregroundStyle(.secondary)
                Text("Device storage")
                    .font(.subheadline.weight(.semibold))
                Spacer()
            }
            Text(info.summary)
                .font(.title3.weight(.semibold))
                .foregroundStyle(.primary)
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.secondary.opacity(0.18))
                    Capsule()
                        .fill(Color.accentColor)
                        .frame(width: max(0, proxy.size.width * info.usedFraction))
                }
            }
            .frame(height: 8)
            .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct LocationRow: View {
    let title: String
    let detail: String
    let systemImage: String
    let tint: Color
    let readOnly: Bool

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: systemImage)
                .font(.body.weight(.semibold))
                .foregroundStyle(.white)
                .frame(width: 32, height: 32)
                .background(tint, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(title)
                        .foregroundStyle(.primary)
                    if readOnly {
                        Text("Read-only")
                            .font(.caption2.weight(.semibold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.secondary.opacity(0.15), in: Capsule())
                            .foregroundStyle(.secondary)
                    }
                }
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        }
        .padding(.vertical, 4)
    }
}
