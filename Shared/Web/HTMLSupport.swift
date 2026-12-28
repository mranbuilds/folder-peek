import Foundation

extension String {
    var htmlEscaped: String {
        var result = ""
        result.reserveCapacity(utf8.count)
        for character in unicodeScalars {
            switch character {
            case "&": result += "&amp;"
            case "<": result += "&lt;"
            case ">": result += "&gt;"
            case "\"": result += "&quot;"
            case "'": result += "&#39;"
            default: result.unicodeScalars.append(character)
            }
        }
        return result
    }

    var base64UTF8: String {
        Data(utf8).base64EncodedString()
    }
}

enum WebResources {
    static func text(_ name: String, _ ext: String, subdirectory: String? = nil) -> String {
        guard let url = Bundle.main.url(forResource: name, withExtension: ext, subdirectory: subdirectory),
              let text = try? String(contentsOf: url, encoding: .utf8) else { return "" }
        return text
    }

    static func scriptSafe(_ script: String) -> String {
        script.replacingOccurrences(of: "</script", with: "<\\/script", options: .caseInsensitive)
    }

    static func makeNonce() -> String {
        UUID().uuidString.replacingOccurrences(of: "-", with: "")
    }

    static func contentSecurityPolicy(nonce: String, allowRemoteImages: Bool = false) -> String {
        let images = allowRemoteImages ? "data: https:" : "data:"
        return "default-src 'none'; style-src 'unsafe-inline'; font-src data:; img-src \(images); script-src 'nonce-\(nonce)'"
    }

    static let decodeScript = """
    function fpDecode(b64) {
      const raw = atob(b64);
      const bytes = new Uint8Array(raw.length);
      for (let i = 0; i < raw.length; i++) bytes[i] = raw.charCodeAt(i);
      return new TextDecoder('utf-8').decode(bytes);
    }
    """
}

enum TextFileLoader {
    struct Loaded {
        let text: String
        let isTruncated: Bool
        let byteCount: Int
    }

    static func load(url: URL, maxBytes: Int = 4 * 1024 * 1024) throws -> Loaded {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        let total = Int((try? handle.seekToEnd()) ?? 0)
        try handle.seek(toOffset: 0)
        var data = try handle.read(upToCount: maxBytes) ?? Data()
        let truncated = total > data.count

        if truncated {
            while let last = data.last, last & 0xC0 == 0x80 { data.removeLast() }
            if let last = data.last, last >= 0xC0 { data.removeLast() }
        }
        return Loaded(text: decode(data), isTruncated: truncated, byteCount: total)
    }

    static func decode(_ data: Data) -> String {
        if data.starts(with: [0xEF, 0xBB, 0xBF]), let text = String(data: data.dropFirst(3), encoding: .utf8) { return text }
        if data.starts(with: [0xFF, 0xFE]) || data.starts(with: [0xFE, 0xFF]), let text = String(data: data, encoding: .utf16) { return text }
        if let text = String(data: data, encoding: .utf8) { return text }
        if let text = String(data: data, encoding: .windowsCP1252) { return text }
        return String(decoding: data, as: UTF8.self)
    }
}

enum Highlight {
    static let commonLanguages: Set<String> = [
        "bash", "c", "cpp", "csharp", "css", "diff", "go", "graphql", "ini", "java", "javascript",
        "json", "kotlin", "less", "lua", "makefile", "markdown", "objectivec", "perl", "php",
        "php-template", "plaintext", "python", "python-repl", "r", "ruby", "rust", "scss", "shell",
        "sql", "swift", "typescript", "vbnet", "wasm", "xml", "yaml"
    ]

    static let aliases: [String: String] = [
        "js": "javascript", "jsx": "javascript", "mjs": "javascript", "cjs": "javascript",
        "ts": "typescript", "tsx": "typescript", "py": "python", "rb": "ruby", "rs": "rust",
        "sh": "bash", "zsh": "bash", "shell": "bash", "console": "shell", "yml": "yaml",
        "html": "xml", "htm": "xml", "xhtml": "xml", "svg": "xml", "plist": "xml", "vue": "xml",
        "objc": "objectivec", "objective-c": "objectivec", "c++": "cpp", "cc": "cpp", "hpp": "cpp",
        "cs": "csharp", "c#": "csharp", "kt": "kotlin", "md": "markdown", "golang": "go",
        "docker": "dockerfile", "tex": "latex", "hs": "haskell", "ex": "elixir", "exs": "elixir",
        "clj": "clojure", "ps": "powershell", "ps1": "powershell", "bat": "dos", "cmd": "dos",
        "toml": "ini", "conf": "ini", "cfg": "ini", "f90": "fortran", "jl": "julia", "m": "matlab",
        "pl": "perl", "proto": "protobuf", "tf": "plaintext", "hcl": "plaintext", "text": "plaintext",
        "txt": "plaintext", "jsonc": "json", "json5": "json", "patch": "diff", "erl": "erlang",
        "ml": "ocaml", "fs": "fsharp", "scm": "scheme", "rkt": "scheme", "sv": "verilog", "v": "verilog"
    ]

    static func canonical(_ name: String) -> String {
        let lowered = name.lowercased()
        return aliases[lowered] ?? lowered
    }

    static func isAvailable(_ language: String) -> Bool {
        let name = canonical(language)
        return commonLanguages.contains(name) || languageURL(name) != nil
    }

    static func languageURL(_ name: String) -> URL? {
        Bundle.main.url(forResource: "\(name).min", withExtension: "js", subdirectory: "HighlightLanguages")
    }

    static func script(including languages: Set<String>) -> String {
        var parts = [WebResources.text("highlight.min", "js")]
        for language in languages.map(canonical).sorted() where !commonLanguages.contains(language) {
            if let url = languageURL(language), let text = try? String(contentsOf: url, encoding: .utf8) {
                parts.append(text)
            }
        }
        return WebResources.scriptSafe(parts.joined(separator: "\n;\n"))
    }

    static var themeCSS: String {
        """
        \(WebResources.text("atom-one-light.min", "css"))
        @media (prefers-color-scheme: dark) {
        \(WebResources.text("atom-one-dark.min", "css"))
        }
        """
    }
}
