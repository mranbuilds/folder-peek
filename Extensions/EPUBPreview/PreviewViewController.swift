import Cocoa
import QuickLookUI
import SwiftUI

class PreviewViewController: NSViewController, QLPreviewingController {

    override func loadView() {
        view = NSView()
        preferredContentSize = NSSize(width: 820, height: 680)
    }

    func preparePreviewOfFile(at url: URL, completionHandler handler: @escaping (Error?) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            let result = Result { try EPUBReader(url: url).read() }
            DispatchQueue.main.async {
                switch result {
                case .success(let book):
                    self.embedPreview(EPUBContentView(book: book, fileName: url.lastPathComponent))
                case .failure(let error):
                    self.embedPreview(PreviewMessageView(
                        symbol: "book.closed",
                        title: "Could not read this book",
                        detail: error.localizedDescription
                    ))
                }
                handler(nil)
            }
        }
    }
}
