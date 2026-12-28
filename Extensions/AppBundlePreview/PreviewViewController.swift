import Cocoa
import QuickLookUI
import SwiftUI

class PreviewViewController: NSViewController, QLPreviewingController {

    override func loadView() {
        view = NSView()
        preferredContentSize = NSSize(width: 860, height: 700)
    }

    func preparePreviewOfFile(at url: URL, completionHandler handler: @escaping (Error?) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            let info = AppBundleInspector.inspect(url: url)
            DispatchQueue.main.async {
                self.embedPreview(AppBundleContentView(info: info, url: url))
                handler(nil)
            }
        }
    }
}
