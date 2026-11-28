import SwiftUI
import UniformTypeIdentifiers

struct FileRow: View {
    let item: FileItem

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: item.symbolName)
                .font(.body)
                .foregroundStyle(tint)
                .frame(width: 28, height: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.name)
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Text(item.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .padding(.vertical, 2)
    }

    private var tint: Color {
        if item.isSymbolicLink { return .secondary }
        if item.isDirectory { return .accentColor }
        guard let type = item.contentType else { return .secondary }
        if type.conforms(to: .image) { return .purple }
        if type.conforms(to: .movie) || type.conforms(to: .video) { return .pink }
        if type.conforms(to: .audio) { return .orange }
        if type.conforms(to: .pdf) { return .red }
        if type.conforms(to: .archive) || type.conforms(to: .zip) { return .brown }
        return .secondary
    }
}
