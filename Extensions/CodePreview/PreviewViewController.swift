import Cocoa
import QuickLookUI

class PreviewViewController: WebPreviewController, QLPreviewingController {

    private static let highlightLimit = 512 * 1024

    func preparePreviewOfFile(at url: URL, completionHandler handler: @escaping (Error?) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            do {
                let loaded = try TextFileLoader.load(url: url)
                let language = Self.detectLanguage(from: url, text: loaded.text)
                let html = Self.buildHTML(loaded: loaded, language: language, fileName: url.lastPathComponent)
                DispatchQueue.main.async {
                    self.present(html: html, completion: handler)
                }
            } catch {
                DispatchQueue.main.async { handler(error) }
            }
        }
    }

    private static func buildHTML(loaded: TextFileLoader.Loaded, language: String?, fileName: String) -> String {
        let code = loaded.text
        var lineCount = 0
        code.enumerateLines { _, _ in lineCount += 1 }
        lineCount = max(lineCount, 1)

        let highlight = code.utf8.count <= highlightLimit
        let languageClass = highlight ? (language.map { "language-\($0)" } ?? "") : "nohighlight"
        let nonce = WebResources.makeNonce()
        let languages: Set<String> = language.map { Set([$0]) } ?? []
        let script = highlight ? Highlight.script(including: languages) : ""
        let languageLabel = language.map(displayName) ?? "Plain Text"

        var notes: [String] = []
        if loaded.isTruncated {
            notes.append("Showing the first \(FileItem.formattedSize(Int64(code.utf8.count))) of \(FileItem.formattedSize(Int64(loaded.byteCount)))")
        } else if !highlight {
            notes.append("Highlighting is off for large files")
        }

        let gutter = (1...lineCount).map(String.init).joined(separator: "\n")

        return """
        <!DOCTYPE html>
        <html>
        <head>
        <meta charset="utf-8">
        <meta http-equiv="Content-Security-Policy" content="\(WebResources.contentSecurityPolicy(nonce: nonce))">
        <style>
        \(Highlight.themeCSS)
        :root { color-scheme: light dark; --bg: #fafafa; --bar: #f0f0f0; --rule: #e1e1e1; --muted: #8a8f98; --gutter: #a0a4ab; --text: #383a42; }
        @media (prefers-color-scheme: dark) {
          :root { --bg: #282c34; --bar: #21252b; --rule: #181a1f; --muted: #636d83; --gutter: #495162; --text: #abb2bf; }
        }
        * { margin: 0; padding: 0; box-sizing: border-box; }
        html, body { background: var(--bg); color: var(--text); }
        body { font-family: -apple-system, BlinkMacSystemFont, sans-serif; -webkit-font-smoothing: antialiased; }
        .header { position: sticky; top: 0; z-index: 2; display: flex; gap: 12px; align-items: center; justify-content: space-between; padding: 8px 16px; background: var(--bar); border-bottom: 1px solid var(--rule); font-size: 12px; color: var(--muted); }
        .header .filename { font-weight: 600; color: var(--text); overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
        .header .meta { white-space: nowrap; }
        .note { padding: 6px 16px; font-size: 11px; color: var(--muted); border-bottom: 1px solid var(--rule); }
        .code-container { display: flex; align-items: flex-start; font-family: 'SF Mono', SFMono-Regular, Menlo, monospace; font-size: 12.5px; line-height: 1.6; }
        .line-numbers { position: sticky; left: 0; padding: 12px 12px 12px 16px; text-align: right; color: var(--gutter); background: var(--bg); user-select: none; -webkit-user-select: none; border-right: 1px solid var(--rule); white-space: pre; min-width: 48px; }
        pre { margin: 0; padding: 12px 16px; flex: 1; white-space: pre; tab-size: 4; }
        code, .hljs { font-family: inherit; font-size: inherit; line-height: inherit; background: transparent !important; padding: 0 !important; overflow: visible !important; }
        ::selection { background: rgba(56, 132, 255, 0.3); }
        </style>
        </head>
        <body>
        <div class="header">
          <span class="filename">\(fileName.htmlEscaped)</span>
          <span class="meta">\(lineCount) lines · \(languageLabel.htmlEscaped)</span>
        </div>
        \(notes.map { "<div class=\"note\">\($0.htmlEscaped)</div>" }.joined())
        <div class="code-container">
          <div class="line-numbers">\(gutter)</div>
          <pre><code class="\(languageClass)">\(code.htmlEscaped)</code></pre>
        </div>
        <script nonce="\(nonce)">\(script)</script>
        <script nonce="\(nonce)">
        if (window.hljs) {
          hljs.configure({ ignoreUnescapedHTML: true });
          const block = document.querySelector('pre code');
          if (block && !block.classList.contains('nohighlight')) {
            const cls = Array.from(block.classList).find(c => c.startsWith('language-'));
            if (!cls || !hljs.getLanguage(cls.slice(9))) {
              block.classList.remove(cls || '');
              if (block.textContent.length < 100000) {
                const result = hljs.highlightAuto(block.textContent);
                block.innerHTML = result.value;
                block.classList.add('hljs');
              }
            } else {
              hljs.highlightElement(block);
            }
          }
        }
        </script>
        </body>
        </html>
        """
    }

    private static func displayName(_ language: String) -> String {
        let names: [String: String] = [
            "javascript": "JavaScript", "typescript": "TypeScript", "objectivec": "Objective-C",
            "cpp": "C++", "csharp": "C#", "xml": "XML / HTML", "json": "JSON", "yaml": "YAML",
            "sql": "SQL", "css": "CSS", "scss": "SCSS", "php": "PHP", "ini": "INI / TOML",
            "latex": "LaTeX", "graphql": "GraphQL", "dockerfile": "Dockerfile", "cmake": "CMake",
            "powershell": "PowerShell", "ocaml": "OCaml", "fsharp": "F#", "vbnet": "VB.NET", "dos": "Batch"
        ]
        return names[language] ?? language.prefix(1).uppercased() + language.dropFirst()
    }

    static func detectLanguage(from url: URL, text: String) -> String? {
        let name = url.lastPathComponent.lowercased()
        let byName: [String: String] = [
            "makefile": "makefile", "gnumakefile": "makefile", "dockerfile": "dockerfile",
            "containerfile": "dockerfile", "cmakelists.txt": "cmake", "podfile": "ruby", "gemfile": "ruby",
            "rakefile": "ruby", "vagrantfile": "ruby", "brewfile": "ruby", "fastfile": "ruby",
            "package.swift": "swift", "build.gradle": "groovy", "jenkinsfile": "groovy",
            ".bashrc": "bash", ".zshrc": "bash", ".profile": "bash", ".gitconfig": "ini",
            ".editorconfig": "ini", "nginx.conf": "nginx"
        ]
        if let language = byName[name] { return language }
        if name.hasPrefix("dockerfile.") { return "dockerfile" }

        let ext = url.pathExtension.lowercased()
        let byExtension: [String: String] = [
            "swift": "swift", "py": "python", "pyw": "python", "pyi": "python", "rb": "ruby",
            "js": "javascript", "mjs": "javascript", "cjs": "javascript", "jsx": "javascript",
            "ts": "typescript", "mts": "typescript", "cts": "typescript", "tsx": "typescript",
            "java": "java", "kt": "kotlin", "kts": "kotlin", "c": "c", "h": "c",
            "cpp": "cpp", "cxx": "cpp", "cc": "cpp", "hpp": "cpp", "hxx": "cpp", "hh": "cpp",
            "m": "objectivec", "mm": "objectivec", "cs": "csharp", "go": "go", "rs": "rust",
            "r": "r", "scala": "scala", "sc": "scala", "groovy": "groovy", "gradle": "groovy",
            "php": "php", "pl": "perl", "pm": "perl", "sh": "bash", "bash": "bash", "zsh": "bash",
            "command": "bash", "fish": "shell", "ps1": "powershell", "psm1": "powershell",
            "bat": "dos", "cmd": "dos", "sql": "sql", "graphql": "graphql", "gql": "graphql",
            "html": "xml", "htm": "xml", "xhtml": "xml", "xml": "xml", "svg": "xml", "plist": "xml",
            "xib": "xml", "storyboard": "xml", "entitlements": "xml", "vue": "xml", "svelte": "xml",
            "css": "css", "scss": "scss", "sass": "scss", "less": "less", "styl": "stylus",
            "json": "json", "jsonc": "json", "geojson": "json", "ipynb": "json",
            "yaml": "yaml", "yml": "yaml", "toml": "ini", "ini": "ini", "cfg": "ini", "conf": "ini",
            "properties": "properties", "md": "markdown", "markdown": "markdown",
            "tex": "latex", "latex": "latex", "sty": "latex", "cls": "latex", "bib": "latex",
            "lua": "lua", "vim": "vim", "ex": "elixir", "exs": "elixir", "erl": "erlang", "hrl": "erlang",
            "hs": "haskell", "lhs": "haskell", "ml": "ocaml", "mli": "ocaml", "fs": "fsharp", "fsx": "fsharp",
            "clj": "clojure", "cljs": "clojure", "edn": "clojure", "dart": "dart", "jl": "julia",
            "v": "verilog", "sv": "verilog", "vhd": "vhdl", "vhdl": "vhdl", "zig": "plaintext",
            "nim": "nim", "cr": "crystal", "elm": "elm", "f90": "fortran", "f95": "fortran", "f": "fortran",
            "cmake": "cmake", "proto": "protobuf", "thrift": "thrift", "tf": "plaintext", "hcl": "plaintext",
            "nix": "nix", "diff": "diff", "patch": "diff", "applescript": "applescript", "scpt": "applescript",
            "asm": "x86asm", "s": "armasm", "glsl": "glsl", "vert": "glsl", "frag": "glsl", "metal": "cpp",
            "matlab": "matlab", "mat": "matlab", "sas": "sas", "stan": "stan", "do": "stata", "ado": "stata",
            "awk": "awk", "tcl": "tcl", "lisp": "lisp", "el": "lisp", "scm": "scheme", "rkt": "scheme",
            "coffee": "coffeescript", "hx": "haxe", "pas": "delphi", "d": "d", "ada": "ada", "adb": "ada",
            "pp": "puppet", "http": "http", "ll": "llvm", "wat": "wasm", "csv": "plaintext", "txt": "plaintext",
            "log": "plaintext", "gitignore": "bash", "env": "bash"
        ]
        if let language = byExtension[ext] { return language }

        if let firstLine = text.prefix(200).split(separator: "\n", maxSplits: 1).first, firstLine.hasPrefix("#!") {
            let shebang = firstLine.lowercased()
            if shebang.contains("python") { return "python" }
            if shebang.contains("node") || shebang.contains("deno") { return "javascript" }
            if shebang.contains("ruby") { return "ruby" }
            if shebang.contains("perl") { return "perl" }
            if shebang.contains("swift") { return "swift" }
            if shebang.contains("sh") { return "bash" }
        }
        return nil
    }
}
