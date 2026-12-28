import Foundation

struct EPUBContributor: Hashable {
    let name: String
    let role: String?

    var roleDescription: String? {
        guard let role = role?.lowercased() else { return nil }
        let names = [
            "aut": "Author", "edt": "Editor", "trl": "Translator", "ill": "Illustrator", "nrt": "Narrator",
            "aui": "Foreword", "aft": "Afterword", "ctb": "Contributor", "pbl": "Publisher", "bkp": "Producer",
            "cov": "Cover design", "dsr": "Designer", "pht": "Photographer", "com": "Compiler", "adp": "Adapter"
        ]
        return names[role] ?? role
    }

    var isAuthor: Bool { role == nil || role?.lowercased() == "aut" }
}

struct EPUBTOCItem: Identifiable {
    let id: Int
    let title: String
    let depth: Int
}

struct EPUBBook {
    var title = ""
    var subtitle: String?
    var contributors: [EPUBContributor] = []
    var publisher: String?
    var date: String?
    var modified: String?
    var languages: [String] = []
    var identifier: String?
    var isbn: String?
    var description: String?
    var subjects: [String] = []
    var rights: String?
    var series: String?
    var seriesIndex: String?
    var version = ""
    var coverImage: Data?
    var toc: [EPUBTOCItem] = []
    var chapterCount = 0
    var imageCount = 0
    var fontCount = 0
    var wordCount = 0
    var wordCountIsPartial = false
    var isProtected = false
    var isFixedLayout = false
    var fileSize: Int64 = 0
    var uncompressedSize: Int64 = 0

    var authors: [EPUBContributor] { contributors.filter(\.isAuthor) }
    var otherContributors: [EPUBContributor] { contributors.filter { !$0.isAuthor } }

    var readingMinutes: Int { max(1, Int((Double(wordCount) / 250).rounded())) }
}

enum EPUBError: Error, LocalizedError {
    case missingContainer
    case missingPackage

    var errorDescription: String? {
        switch self {
        case .missingContainer: return "This file has no META-INF/container.xml, so it isn't a valid EPUB."
        case .missingPackage: return "The EPUB package document could not be found."
        }
    }
}

final class EPUBReader {

    private let archive: ZIPArchive

    private struct ManifestItem {
        let id: String
        let href: String
        let path: String
        let mediaType: String
        let properties: Set<String>
    }

    init(url: URL) throws {
        archive = try ZIPArchive(url: url)
    }

    func read(wordCountBudget: TimeInterval = 2) throws -> EPUBBook {
        var book = EPUBBook()
        book.fileSize = archive.fileSize
        book.uncompressedSize = archive.records.reduce(0) { $0 + Int64(clamping: $1.uncompressedSize) }
        book.isProtected = archive.contains("META-INF/encryption.xml") && encryptionCoversContent()
            || archive.contains("META-INF/rights.xml")

        guard let containerData = try? archive.extract("META-INF/container.xml"),
              let container = EPUBReader.xml(containerData) else { throw EPUBError.missingContainer }

        let rootPath = EPUBReader.elements(container, "rootfile")
            .compactMap { EPUBReader.attribute($0, "full-path") }
            .first ?? archive.records.first { $0.path.lowercased().hasSuffix(".opf") }?.path
        guard let packagePath = rootPath,
              let packageData = try? archive.extract(packagePath),
              let package = EPUBReader.xml(packageData) else { throw EPUBError.missingPackage }

        let baseDirectory = (packagePath as NSString).deletingLastPathComponent
        if let root = package.rootElement() {
            book.version = EPUBReader.attribute(root, "version") ?? ""
        }

        let metadata = EPUBReader.elements(package, "metadata").first
        let metaChildren = metadata?.children?.compactMap { $0 as? XMLElement } ?? []
        var refinements: [String: [String: String]] = [:]
        for meta in metaChildren where meta.localName == "meta" {
            if let refines = EPUBReader.attribute(meta, "refines")?.trimmingCharacters(in: CharacterSet(charactersIn: "#")),
               let property = EPUBReader.attribute(meta, "property") {
                refinements[refines, default: [:]][property] = EPUBReader.text(meta)
            }
        }

        var titles: [(String, String?)] = []
        var seriesFromCollection: (String, String?)?
        for element in metaChildren {
            let value = EPUBReader.text(element)
            let id = EPUBReader.attribute(element, "id")
            let refined = id.flatMap { refinements[$0] } ?? [:]
            switch element.localName ?? "" {
            case "title":
                if !value.isEmpty { titles.append((value, refined["title-type"])) }
            case "creator", "contributor":
                guard !value.isEmpty else { continue }
                let role = EPUBReader.attribute(element, "role") ?? refined["role"] ?? (element.localName == "contributor" ? "ctb" : nil)
                book.contributors.append(EPUBContributor(name: value, role: role))
            case "publisher":
                if book.publisher == nil, !value.isEmpty { book.publisher = value }
            case "date":
                if book.date == nil || EPUBReader.attribute(element, "event") == "publication" { book.date = value }
            case "language":
                if !value.isEmpty { book.languages.append(value) }
            case "identifier":
                let scheme = (EPUBReader.attribute(element, "scheme") ?? refined["identifier-type"] ?? "").lowercased()
                if book.identifier == nil { book.identifier = value }
                if book.isbn == nil, let isbn = EPUBReader.isbn(from: value, scheme: scheme) { book.isbn = isbn }
            case "description":
                if book.description == nil { book.description = HTMLText.plain(value) }
            case "subject":
                if !value.isEmpty { book.subjects.append(value) }
            case "rights":
                if book.rights == nil, !value.isEmpty { book.rights = value }
            case "meta":
                let name = EPUBReader.attribute(element, "name")
                let property = EPUBReader.attribute(element, "property")
                let content = EPUBReader.attribute(element, "content")
                if name == "calibre:series", let content { book.series = content }
                if name == "calibre:series_index", let content { book.seriesIndex = content }
                if property == "belongs-to-collection", EPUBReader.attribute(element, "refines") == nil {
                    seriesFromCollection = (value, refined["group-position"])
                }
                if property == "dcterms:modified" { book.modified = value }
                if property == "rendition:layout", value == "pre-paginated" { book.isFixedLayout = true }
            default:
                break
            }
        }

        if let main = titles.first(where: { $0.1 == "main" }) ?? titles.first {
            book.title = main.0
        }
        if let subtitle = titles.first(where: { $0.1 == "subtitle" }) {
            book.subtitle = subtitle.0
        }
        if book.series == nil, let collection = seriesFromCollection, !collection.0.isEmpty {
            book.series = collection.0
            book.seriesIndex = collection.1
        }

        var manifest: [String: ManifestItem] = [:]
        var manifestOrder: [ManifestItem] = []
        for item in EPUBReader.elements(package, "item") {
            guard let id = EPUBReader.attribute(item, "id"), let href = EPUBReader.attribute(item, "href") else { continue }
            let entry = ManifestItem(
                id: id,
                href: href,
                path: EPUBReader.resolve(href, base: baseDirectory),
                mediaType: (EPUBReader.attribute(item, "media-type") ?? "").lowercased(),
                properties: Set((EPUBReader.attribute(item, "properties") ?? "").split(separator: " ").map(String.init))
            )
            manifest[id] = entry
            manifestOrder.append(entry)
        }
        book.imageCount = manifestOrder.filter { $0.mediaType.hasPrefix("image/") }.count
        book.fontCount = manifestOrder.filter { $0.mediaType.contains("font") || $0.path.lowercased().hasSuffix(".otf") || $0.path.lowercased().hasSuffix(".ttf") || $0.path.lowercased().hasSuffix(".woff") }.count

        let spineElement = EPUBReader.elements(package, "spine").first
        let spine = EPUBReader.elements(package, "itemref").compactMap { EPUBReader.attribute($0, "idref") }.compactMap { manifest[$0] }
        book.chapterCount = spine.count

        book.coverImage = coverData(package: package, manifest: manifest, ordered: manifestOrder, baseDirectory: baseDirectory)

        if let ncxID = spineElement.flatMap({ EPUBReader.attribute($0, "toc") }), let ncx = manifest[ncxID] {
            book.toc = tocFromNCX(path: ncx.path)
        }
        if book.toc.isEmpty, let nav = manifestOrder.first(where: { $0.properties.contains("nav") }) {
            book.toc = tocFromNav(path: nav.path)
        }
        if book.toc.isEmpty, let ncx = manifestOrder.first(where: { $0.mediaType == "application/x-dtbncx+xml" }) {
            book.toc = tocFromNCX(path: ncx.path)
        }

        if !book.isProtected {
            let deadline = Date().addingTimeInterval(wordCountBudget)
            for item in spine where item.mediaType.contains("html") {
                if Date() > deadline {
                    book.wordCountIsPartial = true
                    break
                }
                guard let data = try? archive.extract(item.path, maxSize: 16 * 1024 * 1024) else { continue }
                book.wordCount += HTMLText.wordCount(TextFileLoader.decode(data))
            }
        }

        if book.title.isEmpty {
            book.title = (packagePath as NSString).lastPathComponent
        }
        return book
    }

    private func encryptionCoversContent() -> Bool {
        guard let data = try? archive.extract("META-INF/encryption.xml"),
              let text = String(data: data, encoding: .utf8) else { return true }
        let fontObfuscation = ["http://www.idpf.org/2008/embedding", "http://ns.adobe.com/pdf/enc#RC"]
        let algorithms = text.components(separatedBy: "Algorithm=\"").dropFirst().compactMap { $0.split(separator: "\"").first.map(String.init) }
        return algorithms.contains { !fontObfuscation.contains($0) }
    }

    private func coverData(package: XMLDocument, manifest: [String: ManifestItem], ordered: [ManifestItem], baseDirectory: String) -> Data? {
        func image(_ item: ManifestItem?) -> Data? {
            guard let item, item.mediaType.hasPrefix("image/") else { return nil }
            return try? archive.extract(item.path, maxSize: 24 * 1024 * 1024)
        }

        if let data = image(ordered.first { $0.properties.contains("cover-image") }) { return data }

        if let coverID = EPUBReader.elements(package, "meta").first(where: { EPUBReader.attribute($0, "name") == "cover" }).flatMap({ EPUBReader.attribute($0, "content") }) {
            if let data = image(manifest[coverID]) { return data }
            if let data = image(ordered.first { $0.href == coverID || $0.path.hasSuffix(coverID) }) { return data }
        }

        let coverPages = EPUBReader.elements(package, "reference")
            .filter { EPUBReader.attribute($0, "type")?.lowercased() == "cover" }
            .compactMap { EPUBReader.attribute($0, "href") }
            .map { EPUBReader.resolve($0, base: baseDirectory) }
        let coverXHTML = coverPages + ordered.filter { $0.mediaType.contains("html") && $0.id.lowercased().contains("cover") }.map(\.path)
        for page in coverXHTML {
            guard let data = try? archive.extract(page, maxSize: 2 * 1024 * 1024) else { continue }
            let html = TextFileLoader.decode(data)
            let pattern = "(?:<img[^>]+src|<image[^>]+(?:xlink:)?href)\\s*=\\s*[\"']([^\"']+)[\"']"
            if let range = html.range(of: pattern, options: [.regularExpression, .caseInsensitive]),
               let match = html[range].range(of: "[\"']([^\"']+)[\"']$", options: .regularExpression) {
                let src = String(html[match].dropFirst().dropLast())
                let path = EPUBReader.resolve(src, base: (page as NSString).deletingLastPathComponent)
                if let data = try? archive.extract(path, maxSize: 24 * 1024 * 1024) { return data }
            }
        }

        let guessed = ordered.first { $0.mediaType.hasPrefix("image/") && ($0.id.lowercased().contains("cover") || ($0.href as NSString).lastPathComponent.lowercased().contains("cover")) }
        return image(guessed)
    }

    private func tocFromNCX(path: String) -> [EPUBTOCItem] {
        guard let data = try? archive.extract(path), let document = EPUBReader.xml(data),
              let navMap = EPUBReader.elements(document, "navMap").first else { return [] }
        var items: [EPUBTOCItem] = []
        func walk(_ element: XMLElement, depth: Int) {
            for child in element.children?.compactMap({ $0 as? XMLElement }) ?? [] where child.localName == "navPoint" {
                guard items.count < 1000 else { return }
                let label = child.children?.compactMap { $0 as? XMLElement }.first { $0.localName == "navLabel" }
                let title = label.map(EPUBReader.text) ?? ""
                if !title.isEmpty { items.append(EPUBTOCItem(id: items.count, title: title, depth: depth)) }
                walk(child, depth: depth + 1)
            }
        }
        walk(navMap, depth: 0)
        return items
    }

    private func tocFromNav(path: String) -> [EPUBTOCItem] {
        guard let data = try? archive.extract(path) else { return [] }
        guard let document = EPUBReader.xml(data) ?? (try? XMLDocument(data: data, options: [.documentTidyHTML, .nodeLoadExternalEntitiesNever])) else { return [] }
        let navs = EPUBReader.elements(document, "nav")
        guard let nav = navs.first(where: { EPUBReader.attribute($0, "type") == "toc" }) ?? navs.first else { return [] }
        var items: [EPUBTOCItem] = []
        func walk(_ element: XMLElement, depth: Int) {
            for child in element.children?.compactMap({ $0 as? XMLElement }) ?? [] {
                guard items.count < 1000 else { return }
                switch child.localName ?? "" {
                case "ol", "ul":
                    walk(child, depth: depth)
                case "li":
                    let label = child.children?.compactMap { $0 as? XMLElement }.first { $0.localName == "a" || $0.localName == "span" }
                    let title = label.map(EPUBReader.text) ?? ""
                    if !title.isEmpty { items.append(EPUBTOCItem(id: items.count, title: title, depth: depth)) }
                    for nested in child.children?.compactMap({ $0 as? XMLElement }) ?? [] where nested.localName == "ol" || nested.localName == "ul" {
                        walk(nested, depth: depth + 1)
                    }
                default:
                    break
                }
            }
        }
        walk(nav, depth: 0)
        return items
    }

    static func xml(_ data: Data) -> XMLDocument? {
        try? XMLDocument(data: data, options: [.nodeLoadExternalEntitiesNever])
    }

    static func elements(_ document: XMLDocument, _ localName: String) -> [XMLElement] {
        ((try? document.nodes(forXPath: "//*[local-name()='\(localName)']")) ?? []).compactMap { $0 as? XMLElement }
    }

    static func attribute(_ element: XMLElement, _ localName: String) -> String? {
        element.attributes?.first { ($0.localName ?? $0.name) == localName || $0.name == localName }?.stringValue
    }

    static func text(_ element: XMLElement) -> String {
        (element.stringValue ?? "")
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }

    static func resolve(_ href: String, base: String) -> String {
        let withoutFragment = href.split(separator: "#", maxSplits: 1, omittingEmptySubsequences: false).first.map(String.init) ?? href
        let decoded = withoutFragment.removingPercentEncoding ?? withoutFragment
        var components: [String] = decoded.hasPrefix("/") ? [] : base.split(separator: "/").map(String.init)
        for part in decoded.split(separator: "/") {
            switch part {
            case ".": continue
            case "..": if !components.isEmpty { components.removeLast() }
            default: components.append(String(part))
            }
        }
        return components.joined(separator: "/")
    }

    static func isbn(from value: String, scheme: String) -> String? {
        var candidate = value.lowercased()
        for prefix in ["urn:isbn:", "isbn:", "isbn "] where candidate.hasPrefix(prefix) {
            candidate = String(candidate.dropFirst(prefix.count))
        }
        let digits = candidate.filter { $0.isNumber || $0 == "x" }
        let looksLikeISBN = (digits.count == 13 && (digits.hasPrefix("978") || digits.hasPrefix("979"))) || digits.count == 10
        guard scheme.contains("isbn") || value.lowercased().contains("isbn") || (looksLikeISBN && candidate.allSatisfy { $0.isNumber || $0 == "-" || $0 == "x" || $0 == " " }) else { return nil }
        return looksLikeISBN ? digits.uppercased() : nil
    }
}

enum HTMLText {
    private static let entities: [String: String] = [
        "amp": "&", "lt": "<", "gt": ">", "quot": "\"", "apos": "'", "nbsp": " ", "mdash": "—", "ndash": "–",
        "hellip": "…", "lsquo": "‘", "rsquo": "’", "ldquo": "“", "rdquo": "”", "copy": "©", "reg": "®", "eacute": "é"
    ]

    static func decodeEntities(_ text: String) -> String {
        guard text.contains("&") else { return text }
        var result = ""
        var index = text.startIndex
        while index < text.endIndex {
            if text[index] == "&", let semicolon = text[index...].prefix(12).firstIndex(of: ";") {
                let name = String(text[text.index(after: index)..<semicolon])
                var replacement: String?
                if name.hasPrefix("#x") || name.hasPrefix("#X"), let code = UInt32(name.dropFirst(2), radix: 16), let scalar = Unicode.Scalar(code) {
                    replacement = String(Character(scalar))
                } else if name.hasPrefix("#"), let code = UInt32(name.dropFirst()), let scalar = Unicode.Scalar(code) {
                    replacement = String(Character(scalar))
                } else {
                    replacement = entities[name]
                }
                if let replacement {
                    result += replacement
                    index = text.index(after: semicolon)
                    continue
                }
            }
            result.append(text[index])
            index = text.index(after: index)
        }
        return result
    }

    static func plain(_ html: String) -> String {
        var text = html.replacingOccurrences(of: "(?i)<br\\s*/?>|</p>|</div>|</li>", with: "\n", options: .regularExpression)
        text = text.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
        text = decodeEntities(text)
        let lines = text.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }
        return lines.joined(separator: "\n")
            .replacingOccurrences(of: "\n{3,}", with: "\n\n", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func wordCount(_ html: String) -> Int {
        var body = html
        if let start = body.range(of: "<body", options: .caseInsensitive) {
            body = String(body[start.lowerBound...])
        }
        body = body.replacingOccurrences(of: "(?is)<(script|style)[^>]*>.*?</\\1>", with: " ", options: .regularExpression)
        body = body.replacingOccurrences(of: "<[^>]+>", with: " ", options: .regularExpression)
        body = decodeEntities(body)
        var count = 0
        body.enumerateSubstrings(in: body.startIndex..<body.endIndex, options: [.byWords, .substringNotRequired]) { _, _, _, _ in
            count += 1
        }
        return count
    }
}
