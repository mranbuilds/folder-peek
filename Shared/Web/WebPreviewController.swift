import Cocoa
import WebKit

class WebPreviewController: NSViewController, WKNavigationDelegate {

    private(set) var webView: WKWebView!
    private var pendingHandler: ((Error?) -> Void)?
    private var timeoutWork: DispatchWorkItem?

    override func loadView() {
        let configuration = WKWebViewConfiguration()
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = false
        configuration.websiteDataStore = .nonPersistent()

        webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = self
        webView.allowsMagnification = true
        webView.setValue(false, forKey: "drawsBackground")
        view = webView
        preferredContentSize = NSSize(width: 900, height: 700)
    }

    func present(html: String, completion handler: @escaping (Error?) -> Void) {
        finish(nil)
        pendingHandler = handler
        let work = DispatchWorkItem { [weak self] in self?.finish(nil) }
        timeoutWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 5, execute: work)
        webView.loadHTMLString(html, baseURL: nil)
    }

    private func finish(_ error: Error?) {
        timeoutWork?.cancel()
        timeoutWork = nil
        guard let handler = pendingHandler else { return }
        pendingHandler = nil
        handler(error)
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        finish(nil)
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        finish(nil)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        finish(nil)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        finish(nil)
    }

    func webView(_ webView: WKWebView,
                 decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard navigationAction.navigationType == .linkActivated, let url = navigationAction.request.url else {
            decisionHandler(.allow)
            return
        }
        if let scheme = url.scheme?.lowercased(), ["http", "https", "mailto"].contains(scheme) {
            NSWorkspace.shared.open(url)
            decisionHandler(.cancel)
            return
        }
        decisionHandler(url.fragment != nil && url.scheme == "about" ? .allow : .cancel)
    }
}
