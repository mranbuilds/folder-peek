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
            let result = FolderScanner().scan(url: url)

            DispatchQueue.main.async {
                if result.readError {
                    self.embedPreview(PreviewMessageView(
                        symbol: "lock.fill",
                        title: "Could not read this folder",
                        detail: "Quick Look was not given access to its contents."
                    ))
                } else {
                    self.embedPreview(FolderContentView(
                        folderName: url.lastPathComponent,
                        folderURL: url,
                        items: result.items,
                        statistics: result.statistics
                    ))
                }
                handler(nil)
            }
        }
    }
}
