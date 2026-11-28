import QuickLook
import SwiftUI
import UIKit

/// Hosts `QLPreviewController` as a child so PDFs and other system previews get a real view hierarchy.
struct QuickLookPreview: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> QuickLookHostController {
        let host = QuickLookHostController()
        host.previewURL = url
        return host
    }

    func updateUIViewController(_ host: QuickLookHostController, context: Context) {
        host.previewURL = url
    }
}

final class QuickLookHostController: UIViewController, QLPreviewControllerDataSource {
    var previewURL: URL? {
        didSet {
            guard previewURL != oldValue, isViewLoaded else { return }
            previewController.reloadData()
        }
    }

    private let previewController = QLPreviewController()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        previewController.dataSource = self
        addChild(previewController)
        previewController.view.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(previewController.view)
        NSLayoutConstraint.activate([
            previewController.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            previewController.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            previewController.view.topAnchor.constraint(equalTo: view.topAnchor),
            previewController.view.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        previewController.didMove(toParent: self)
        previewController.reloadData()
    }

    func numberOfPreviewItems(in controller: QLPreviewController) -> Int {
        previewURL == nil ? 0 : 1
    }

    func previewController(_ controller: QLPreviewController, previewItemAt index: Int) -> QLPreviewItem {
        let itemURL = previewURL ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
        return itemURL as NSURL
    }
}
