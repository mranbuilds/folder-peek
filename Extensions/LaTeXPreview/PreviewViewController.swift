import Cocoa
import QuickLookUI

class PreviewViewController: WebPreviewController, QLPreviewingController {

    enum Kind: String {
        case tex
        case bib
        case source
    }

    func preparePreviewOfFile(at url: URL, completionHandler handler: @escaping (Error?) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            do {
                let loaded = try TextFileLoader.load(url: url, maxBytes: 3 * 1024 * 1024)
                let html = Self.buildHTML(text: loaded.text, kind: Self.kind(for: url, text: loaded.text), fileName: url.lastPathComponent, truncated: loaded.isTruncated)
                DispatchQueue.main.async {
                    self.present(html: html, completion: handler)
                }
            } catch {
                DispatchQueue.main.async { handler(error) }
            }
        }
    }

    static func kind(for url: URL, text: String) -> Kind {
        switch url.pathExtension.lowercased() {
        case "bib", "bibtex": return .bib
        case "sty", "cls", "dtx", "ins", "bst", "clo", "def", "cfg": return .source
        default:
            let head = text.prefix(4000)
            if head.contains("\\ProvidesPackage") || head.contains("\\ProvidesClass") { return .source }
            return .tex
        }
    }

    static func buildHTML(text: String, kind: Kind, fileName: String, truncated: Bool) -> String {
        let nonce = WebResources.makeNonce()
        let needsMath = kind == .tex
        let katexJS = needsMath ? WebResources.scriptSafe(WebResources.text("katex.min", "js") + "\n;\n" + WebResources.text("mhchem.min", "js")) : ""
        let katexCSS = needsMath ? WebResources.text("katex-inline.min", "css") : ""
        let highlightJS = Highlight.script(including: ["latex"])
        let renderJS = WebResources.scriptSafe(WebResources.text("latex-render", "js"))
        let pageJS = WebResources.scriptSafe(WebResources.text("latex-page", "js"))
        let pageCSS = WebResources.text("latex-page", "css")

        let tabs: String
        switch kind {
        case .tex:
            tabs = "<div class=\"tabs\"><button data-mode=\"document\">Document</button><button data-mode=\"source\">Source</button></div>"
        case .bib:
            tabs = "<div class=\"tabs\"><button data-mode=\"references\">Entries</button><button data-mode=\"source\">Source</button></div>"
        case .source:
            tabs = ""
        }
        let truncatedNote = truncated ? "<span class=\"chip\">Large file, showing the beginning</span>" : ""

        return """
        <!DOCTYPE html>
        <html>
        <head>
        <meta charset="utf-8">
        <meta http-equiv="Content-Security-Policy" content="\(WebResources.contentSecurityPolicy(nonce: nonce))">
        <style>
        \(katexCSS)
        \(Highlight.themeCSS)
        \(pageCSS)
        </style>
        </head>
        <body>
        <div class="bar">
          <span class="filename">\(fileName.htmlEscaped)</span>
          \(tabs)
          \(truncatedNote)
          <span class="spacer"></span>
          <span class="stats" id="stats"></span>
        </div>
        <div id="info" class="info hidden"></div>
        <article id="document" class="paper hidden"></article>
        <div id="references" class="hidden"></div>
        <div id="source" class="source hidden"></div>
        <script nonce="\(nonce)">\(katexJS)</script>
        <script nonce="\(nonce)">\(highlightJS)</script>
        <script nonce="\(nonce)">\(renderJS)</script>
        <script nonce="\(nonce)">
        \(WebResources.decodeScript)
        window.FP_CONFIG = { kind: "\(kind.rawValue)", source: "\(text.base64UTF8)" };
        </script>
        <script nonce="\(nonce)">\(pageJS)</script>
        </body>
        </html>
        """
    }
}
