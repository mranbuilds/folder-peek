import Cocoa
import QuickLookUI
import SwiftUI

class PreviewViewController: NSViewController, QLPreviewingController {

    override func loadView() {
        view = NSView()
        preferredContentSize = NSSize(width: 820, height: 600)
    }

    func preparePreviewOfFile(at url: URL, completionHandler handler: @escaping (Error?) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            let result = Result { try ArchiveLoader.load(url: url) }
            DispatchQueue.main.async {
                switch result {
                case .success(let listing):
                    self.embedPreview(ArchiveContentView(archiveName: url.lastPathComponent, listing: listing))
                case .failure(let error):
                    self.embedPreview(PreviewMessageView(
                        symbol: "exclamationmark.triangle",
                        title: "Could not read archive",
                        detail: error.localizedDescription
                    ))
                }
                handler(nil)
            }
        }
    }
}
