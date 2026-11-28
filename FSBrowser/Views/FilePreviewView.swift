import SwiftUI
import UIKit

struct FilePreviewView: View {
    @EnvironmentObject private var appModel: AppModel

    let url: URL

    @State private var payload: PreviewPayload?
    @State private var details: ItemDetails?
    @State private var mode: PreviewMode = .unavailable
    @State private var text: String?
    @State private var image: UIImage?
    @State private var showHex = false
    @State private var showQuickLook = false
    @State private var showDetails = false
    @State private var showEditor = false
    @State private var editable = false
    @State private var shareRequest: ShareRequest?
    @State private var isLoading = true
    @State private var errorMessage: String?
    @State private var statusNote: String?

    var body: some View {
        Group {
            if isLoading {
                ProgressView("Loading")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                previewBody
            }
        }
        .navigationTitle(url.lastPathComponent)
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .top) {
            if let note = bannerNote {
                Text(note)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(8)
                    .background(.thinMaterial)
            }
        }
        .toolbar {
            ToolbarItemGroup(placement: .navigationBarTrailing) {
                if editable {
                    Button {
                        showEditor = true
                    } label: {
                        Image(systemName: "pencil")
                    }
                    .accessibilityLabel("Edit text")
                }
                if payload != nil {
                    Button {
                        showHex.toggle()
                    } label: {
                        Image(systemName: showHex ? "text.alignleft" : "number")
                    }
                    .accessibilityLabel(showHex ? "Show text" : "Show hexadecimal")
                }
                Button {
                    showDetails = true
                } label: {
                    Image(systemName: "info.circle")
                }
                .accessibilityLabel("Details")
                shareMenu
            }
        }
        .sheet(isPresented: $showEditor) {
            if let text = text {
                TextEditorView(url: url, initialText: text) {
                    Task { await load() }
                }
            }
        }
        .sheet(isPresented: $showDetails) {
            NavigationStack {
                ItemDetailsView(url: url)
            }
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
        .sheet(item: $shareRequest) { request in
            ShareSheet(items: [request.url])
                .ignoresSafeArea()
        }
        .fullScreenCover(isPresented: $showQuickLook) {
            NavigationStack {
                QuickLookPreview(url: url)
                    .ignoresSafeArea(edges: .bottom)
                    .navigationTitle(url.lastPathComponent)
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Done") { showQuickLook = false }
                        }
                    }
            }
        }
        .task {
            await load()
        }
        .errorAlert($errorMessage)
    }

    @ViewBuilder
    private var previewBody: some View {
        if showHex, let data = payload?.data {
            scrollingMonospace(PreviewClassifier.hexDump(data), wraps: false)
        } else {
            switch mode {
            case .text:
                scrollingMonospace(text ?? "", wraps: true)
            case .image:
                imageBody
            case .quickLook:
                QuickLookPreview(url: url)
            case .unavailable:
                unavailableBody
            }
        }
    }

    private var imageBody: some View {
        ScrollView {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .padding()
            } else {
                unavailableBody
            }
        }
    }

    private var unavailableBody: some View {
        ScrollView {
            VStack(spacing: 16) {
                ContentMessage(
                    systemImage: "doc",
                    title: "Cannot preview this file",
                    message: statusNote ?? "There is no inline viewer for this file. You can still inspect its details, show the bytes, or try Quick Look."
                )
                .frame(maxHeight: 280)
                if let details {
                    VStack(alignment: .leading, spacing: 6) {
                        metadataLine("Size", details.sizeDescription)
                        metadataLine("Modified", details.modified.map(DateFormatting.string(for:)) ?? "Unavailable")
                        metadataLine("Type", details.typeDescription ?? details.typeIdentifier ?? "Unknown")
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 24)
                }
                VStack(spacing: 10) {
                    if payload != nil {
                        Button("Show Hex") { showHex = true }
                            .buttonStyle(.bordered)
                    }
                    Button("Open in Quick Look") { showQuickLook = true }
                        .buttonStyle(.borderedProminent)
                }
            }
            .padding(.bottom, 24)
        }
    }

    private func scrollingMonospace(_ value: String, wraps: Bool) -> some View {
        let shown = value.isEmpty ? "This file is empty." : value
        let axes: Axis.Set = wraps ? .vertical : [.horizontal, .vertical]
        return ScrollView(axes) {
            Text(shown)
                .font(.system(size: 13, design: .monospaced))
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                .fixedSize(horizontal: !wraps, vertical: true)
        }
    }

    private func metadataLine(_ title: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .foregroundStyle(.secondary)
                .frame(width: 88, alignment: .leading)
            Text(value)
                .textSelection(.enabled)
        }
        .font(.subheadline)
    }

    private var shareMenu: some View {
        Menu {
            ShareLink(item: url) {
                Label("Share Link", systemImage: "link")
            }
            Button {
                shareRequest = ShareRequest(url: url)
            } label: {
                Label("Share File", systemImage: "square.and.arrow.up")
            }
        } label: {
            Image(systemName: "square.and.arrow.up")
        }
        .accessibilityLabel("Share")
    }

    private var bannerNote: String? {
        guard let payload, payload.truncated else { return statusNote }
        let showingHexOrText = showHex || mode == .text
        guard showingHexOrText else { return statusNote }
        let shown = ByteFormatting.string(for: Int64(payload.data.count))
        let total = ByteFormatting.string(for: payload.totalSize)
        return "Showing the first \(shown) of \(total)."
    }

    private func load() async {
        isLoading = true
        editable = false
        defer { isLoading = false }
        let service = appModel.fileSystem
        let target = url
        do {
            let loadedDetails = try await Task.detached {
                try service.details(for: target)
            }.value
            details = loadedDetails
            let preliminary = PreviewClassifier.mode(
                typeIdentifier: loadedDetails.typeIdentifier,
                sample: Data()
            )
            let limit = preliminary == .image ? PreviewLimits.image : PreviewLimits.text
            let loaded = try await Task.detached {
                try service.readPreviewData(at: target, maxBytes: limit)
            }.value
            payload = loaded
            apply(payload: loaded, typeIdentifier: loaded.typeIdentifier ?? loadedDetails.typeIdentifier)
            // Only offer editing for a fully loaded UTF-8 text file in a writable location.
            if mode == .text, !loaded.truncated, let text, text.data(using: .utf8) != nil {
                editable = service.isWritableDirectory(target.deletingLastPathComponent())
            }
        } catch is CancellationError {
            return
        } catch {
            errorMessage = error.localizedDescription
            mode = .unavailable
            statusNote = error.localizedDescription
        }
    }

    private func apply(payload: PreviewPayload, typeIdentifier: String?) {
        let resolved = PreviewClassifier.mode(typeIdentifier: typeIdentifier, sample: payload.data)
        statusNote = nil
        switch resolved {
        case .image:
            if payload.truncated {
                mode = .unavailable
                statusNote = "This image is too large to open inline. Use Quick Look."
            } else if let uiImage = UIImage(data: payload.data) {
                image = uiImage
                mode = .image
            } else {
                mode = .unavailable
                statusNote = "The image data could not be decoded."
            }
        case .text:
            if let decoded = PreviewClassifier.decodeText(payload.data) {
                text = decoded
                mode = .text
            } else {
                text = nil
                mode = .unavailable
                showHex = true
                statusNote = "This file could not be read as text. Showing a hexadecimal view instead."
            }
        case .quickLook:
            mode = .quickLook
        case .unavailable:
            mode = .unavailable
        }
    }
}
