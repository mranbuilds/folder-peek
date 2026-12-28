import Cocoa
import QuickLookUI

class PreviewViewController: WebPreviewController, QLPreviewingController {

    func preparePreviewOfFile(at url: URL, completionHandler handler: @escaping (Error?) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            do {
                let loaded = try TextFileLoader.load(url: url)
                let html = Self.buildHTML(markdown: loaded.text, fileName: url.lastPathComponent, truncated: loaded.isTruncated)
                DispatchQueue.main.async {
                    self.present(html: html, completion: handler)
                }
            } catch {
                DispatchQueue.main.async { handler(error) }
            }
        }
    }

    static func splitFrontMatter(_ text: String) -> (frontMatter: [(String, String)], body: String) {
        let normalized = text.replacingOccurrences(of: "\r\n", with: "\n")
        guard normalized.hasPrefix("---\n") else { return ([], normalized) }
        let rest = normalized.dropFirst(4)
        guard let end = rest.range(of: "\n---\n") ?? rest.range(of: "\n...\n") else { return ([], normalized) }
        let block = rest[rest.startIndex..<end.lowerBound]
        var pairs: [(String, String)] = []
        for line in block.split(separator: "\n") {
            guard !line.hasPrefix(" "), !line.hasPrefix("\t"), let colon = line.firstIndex(of: ":") else { continue }
            let key = line[line.startIndex..<colon].trimmingCharacters(in: .whitespaces)
            var value = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
            if value.count >= 2, let first = value.first, let last = value.last, first == last, first == "\"" || first == "'" {
                value = String(value.dropFirst().dropLast())
            }
            if !key.isEmpty { pairs.append((key, value)) }
        }
        return (pairs, String(rest[end.upperBound...]))
    }

    static func fenceLanguages(in text: String) -> Set<String> {
        guard let regex = try? NSRegularExpression(pattern: "^[ \\t]{0,3}(?:```|~~~)[ \\t]*([A-Za-z0-9_+#.-]+)", options: [.anchorsMatchLines]) else { return [] }
        let range = NSRange(text.startIndex..., in: text)
        var result: Set<String> = []
        regex.enumerateMatches(in: text, range: range) { match, _, _ in
            if let match, let languageRange = Range(match.range(at: 1), in: text) {
                result.insert(String(text[languageRange]).lowercased())
            }
        }
        return result
    }

    static func containsMath(_ text: String) -> Bool {
        text.range(of: "\\$\\$[\\s\\S]+?\\$\\$|\\$[^\\s$][^$\\n]*?[^\\s$\\\\]\\$|\\$[^\\s$]\\$", options: .regularExpression) != nil
    }

    private static func buildHTML(markdown: String, fileName: String, truncated: Bool) -> String {
        let (frontMatter, body) = splitFrontMatter(markdown)
        let nonce = WebResources.makeNonce()
        let markedJS = WebResources.scriptSafe(WebResources.text("marked.min", "js"))
        let githubCSS = WebResources.text("github-markdown", "css")
        let highlightJS = Highlight.script(including: fenceLanguages(in: body))
        let math = containsMath(body)
        let katexJS = math ? WebResources.scriptSafe(WebResources.text("katex.min", "js")) : ""
        let katexCSS = math ? WebResources.text("katex-inline.min", "css") : ""

        let frontMatterHTML: String
        if frontMatter.isEmpty {
            frontMatterHTML = ""
        } else {
            let rows = frontMatter.map { "<tr><th>\($0.0.htmlEscaped)</th><td>\($0.1.htmlEscaped)</td></tr>" }.joined()
            frontMatterHTML = "<table class=\"front-matter\">\(rows)</table>"
        }
        let truncatedHTML = truncated ? "<div class=\"note\">This file is large. Only the beginning is shown.</div>" : ""

        return """
        <!DOCTYPE html>
        <html>
        <head>
        <meta charset="utf-8">
        <meta http-equiv="Content-Security-Policy" content="\(WebResources.contentSecurityPolicy(nonce: nonce, allowRemoteImages: true))">
        <style>
        \(githubCSS)
        \(Highlight.themeCSS)
        \(katexCSS)
        :root { color-scheme: light dark; }
        html, body { background: #ffffff; }
        @media (prefers-color-scheme: dark) { html, body { background: #0d1117; } }
        body { font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Helvetica, Arial, sans-serif; padding: 0; margin: 0; -webkit-font-smoothing: antialiased; }
        .header { position: sticky; top: 0; z-index: 10; display: flex; align-items: center; justify-content: space-between; padding: 8px 24px; background: rgba(246, 248, 250, 0.85); -webkit-backdrop-filter: blur(10px); backdrop-filter: blur(10px); border-bottom: 1px solid #d0d7de; font-size: 13px; color: #656d76; }
        .header .filename { font-weight: 600; color: #1f2328; }
        @media (prefers-color-scheme: dark) {
          .header { background: rgba(22, 27, 34, 0.85); border-bottom-color: #30363d; color: #8b949e; }
          .header .filename { color: #e6edf3; }
        }
        .note { margin: 16px 32px 0; padding: 8px 12px; border-radius: 6px; font-size: 12px; background: rgba(212, 167, 44, 0.15); }
        .markdown-body { padding: 24px 32px 48px; max-width: 980px; margin: 0 auto; }
        .markdown-body img { max-width: 100%; border-radius: 6px; }
        .markdown-body pre { border-radius: 8px; overflow-x: auto; }
        .markdown-body pre code.hljs { padding: 0; background: transparent; }
        .markdown-body code { font-family: 'SF Mono', SFMono-Regular, Menlo, monospace; font-size: 0.9em; }
        .markdown-body table.front-matter { font-size: 12px; margin-bottom: 24px; }
        .markdown-body table.front-matter th { text-align: left; white-space: nowrap; }
        .math-display { overflow-x: auto; margin: 1em 0; }
        </style>
        </head>
        <body>
        <div class="header">
          <span class="filename">\(fileName.htmlEscaped)</span>
          <span id="stats"></span>
        </div>
        \(truncatedHTML)
        <article class="markdown-body">\(frontMatterHTML)<div id="content"></div></article>
        <script nonce="\(nonce)">\(markedJS)</script>
        <script nonce="\(nonce)">\(highlightJS)</script>
        <script nonce="\(nonce)">\(katexJS)</script>
        <script nonce="\(nonce)">
        \(WebResources.decodeScript)
        const source = fpDecode("\(body.base64UTF8)");
        function renderMath(tex, display) {
          if (!window.katex) return (display ? '$$' : '$') + tex + (display ? '$$' : '$');
          try { return katex.renderToString(tex, { displayMode: display, throwOnError: false, strict: 'ignore' }); }
          catch (e) { return tex; }
        }
        marked.use({
          gfm: true,
          extensions: [
            {
              name: 'mathBlock', level: 'block',
              start(src) { const i = src.indexOf('$$'); return i < 0 ? undefined : i; },
              tokenizer(src) {
                const m = /^\\$\\$([\\s\\S]+?)\\$\\$[ \\t]*(?:\\n|$)/.exec(src);
                if (m && window.katex) return { type: 'mathBlock', raw: m[0], text: m[1].trim() };
              },
              renderer(token) { return '<div class="math-display">' + renderMath(token.text, true) + '</div>'; }
            },
            {
              name: 'mathInline', level: 'inline',
              start(src) { const i = src.indexOf('$'); return i < 0 ? undefined : i; },
              tokenizer(src) {
                if (!window.katex) return;
                let m = /^\\$\\$([^$]+?)\\$\\$/.exec(src);
                if (m) return { type: 'mathInline', raw: m[0], text: m[1], display: true };
                m = /^\\$(?![\\s$])((?:\\\\.|[^\\\\$\\n])+?)(?<![\\s\\\\])\\$(?![0-9])/.exec(src);
                if (m) return { type: 'mathInline', raw: m[0], text: m[1], display: false };
              },
              renderer(token) { return renderMath(token.text, token.display); }
            }
          ]
        });
        document.getElementById('content').innerHTML = marked.parse(source);
        if (window.hljs) {
          hljs.configure({ ignoreUnescapedHTML: true });
          document.querySelectorAll('pre code').forEach(block => {
            const cls = Array.from(block.classList).find(c => c.startsWith('language-'));
            if (cls && hljs.getLanguage(cls.slice(9))) hljs.highlightElement(block);
          });
        }
        const words = (document.getElementById('content').innerText.match(/\\S+/g) || []).length;
        document.getElementById('stats').textContent = words.toLocaleString() + ' words · ' + Math.max(1, Math.round(words / 230)) + ' min read';
        </script>
        </body>
        </html>
        """
    }
}
