import SwiftUI

struct FilePreviewView: View {
    let fileURL: URL
    @Environment(\.dismiss) private var dismiss
    @State private var content = ""
    @State private var message: String?

    var body: some View {
        NavigationStack {
            Group {
                if let message {
                    ContentUnavailableView("Không thể xem trước", systemImage: "doc.questionmark", description: Text(message))
                } else {
                    ScrollView {
                        Text(content).font(.system(.footnote, design: .monospaced))
                            .frame(maxWidth: .infinity, alignment: .leading).textSelection(.enabled).padding()
                    }
                }
            }
            .navigationTitle(fileURL.lastPathComponent)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("Đóng") { dismiss() } }
                ToolbarItem(placement: .topBarTrailing) {
                    ShareLink(item: fileURL) { Image(systemName: "square.and.arrow.up") }
                }
            }
        }
        .task { loadPreview() }
    }

    private func loadPreview() {
        do {
            let values = try fileURL.resourceValues(forKeys: [.fileSizeKey])
            guard (values.fileSize ?? 0) <= 2 * 1024 * 1024 else {
                message = "File lớn hơn 2 MB. Bạn vẫn có thể xuất file bằng nút chia sẻ."; return
            }
            let ext = fileURL.pathExtension.lowercased()
            if ext == "plist" {
                let data = try Data(contentsOf: fileURL)
                let object = try PropertyListSerialization.propertyList(from: data, options: [], format: nil)
                let formatted = try PropertyListSerialization.data(fromPropertyList: object, format: .xml, options: 0)
                content = String(data: formatted, encoding: .utf8) ?? "Không giải mã được PLIST."
            } else if ["txt", "json", "xml", "log", "md", "csv"].contains(ext) {
                content = try String(contentsOf: fileURL, encoding: .utf8)
            } else {
                message = "Định dạng này chưa hỗ trợ xem trước. Bạn có thể xuất file bằng nút chia sẻ."
            }
        } catch {
            message = error.localizedDescription
        }
    }
}
