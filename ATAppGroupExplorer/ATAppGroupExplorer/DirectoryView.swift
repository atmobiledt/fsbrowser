import SwiftUI

struct DirectoryEntry: Identifiable {
    let url: URL
    let isDirectory: Bool
    var id: String { url.path }
}

struct DirectoryView: View {
    let directory: URL
    @State private var entries: [DirectoryEntry] = []
    @State private var searchText = ""
    @State private var selectedFile: URL?
    @State private var showingPreview = false

    private var filtered: [DirectoryEntry] {
        guard !searchText.isEmpty else { return entries }
        return entries.filter { $0.url.lastPathComponent.localizedCaseInsensitiveContains(searchText) }
    }

    var body: some View {
        List {
            Section {
                HStack {
                    Image(systemName: "folder.fill").foregroundStyle(.cyan)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(directory.lastPathComponent.isEmpty ? "App Group Container" : directory.lastPathComponent).font(.headline)
                        Text(directory.path).font(.caption2).foregroundStyle(.secondary).textSelection(.enabled)
                    }
                }.padding(.vertical, 5)
            }
            Section("NỘI DUNG · \(filtered.count) MỤC") {
                if filtered.isEmpty {
                    ContentUnavailableView(searchText.isEmpty ? "Thư mục trống" : "Không tìm thấy", systemImage: "folder", description: Text("Không có mục phù hợp trong thư mục này."))
                }
                ForEach(filtered) { entry in
                    if entry.isDirectory {
                        NavigationLink {
                            DirectoryView(directory: entry.url)
                        } label: {
                            EntryRow(entry: entry)
                        }
                    } else {
                        Button {
                            selectedFile = entry.url
                            showingPreview = true
                        } label: {
                            EntryRow(entry: entry)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .navigationTitle("Duyệt tệp")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $searchText, prompt: "Tìm file hoặc thư mục")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { loadEntries() } label: { Image(systemName: "arrow.clockwise") }
            }
        }
        .onAppear(perform: loadEntries)
        .sheet(isPresented: $showingPreview) {
            if let selectedFile { FilePreviewView(fileURL: selectedFile) }
        }
    }

    private func loadEntries() {
        let keys: [URLResourceKey] = [.isDirectoryKey, .fileSizeKey, .contentModificationDateKey]
        let urls = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles])) ?? []
        entries = urls.map { url in
            let isDir = (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
            return DirectoryEntry(url: url, isDirectory: isDir)
        }.sorted {
            if $0.isDirectory != $1.isDirectory { return $0.isDirectory }
            return $0.url.lastPathComponent.localizedStandardCompare($1.url.lastPathComponent) == .orderedAscending
        }
    }
}

private struct EntryRow: View {
    let entry: DirectoryEntry
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: entry.isDirectory ? "folder.fill" : iconName)
                .font(.title3).foregroundStyle(entry.isDirectory ? .cyan : .secondary).frame(width: 28)
            VStack(alignment: .leading, spacing: 3) {
                Text(entry.url.lastPathComponent).font(.subheadline.weight(.medium)).lineLimit(1)
                if !entry.isDirectory, let size = try? entry.url.resourceValues(forKeys: [.fileSizeKey]).fileSize {
                    Text(ByteCountFormatter.string(fromByteCount: Int64(size), countStyle: .file)).font(.caption).foregroundStyle(.secondary)
                } else if entry.isDirectory {
                    Text("Thư mục").font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer()
            if !entry.isDirectory { Image(systemName: "eye").font(.caption).foregroundStyle(.tertiary) }
        }
        .contentShape(Rectangle()).padding(.vertical, 3)
    }
    private var iconName: String {
        switch entry.url.pathExtension.lowercased() {
        case "plist": return "doc.badge.gearshape"
        case "json": return "curlybraces"
        case "txt", "log", "xml", "md": return "doc.text"
        case "jpg", "jpeg", "png", "heic": return "photo"
        case "db", "sqlite": return "cylinder"
        default: return "doc"
        }
    }
}
