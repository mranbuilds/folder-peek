import Foundation

enum ArchiveError: Error, LocalizedError {
    case tooSmall
    case unrecognizedFormat
    case unsupportedFormat(String)
    case corrupted(String)
    case entryNotFound(String)
    case entryTooLarge(String)
    case encryptedEntry(String)
    case unsupportedCompression(UInt16)
    case decompressionFailed

    var errorDescription: String? {
        switch self {
        case .tooSmall: return "The file is too small to be an archive."
        case .unrecognizedFormat: return "This archive format isn't recognized."
        case .unsupportedFormat(let name): return "\(name) archives aren't supported yet."
        case .corrupted(let detail): return "The archive appears to be damaged (\(detail))."
        case .entryNotFound(let path): return "\(path) is missing from the archive."
        case .entryTooLarge(let path): return "\(path) is too large to read."
        case .encryptedEntry(let path): return "\(path) is encrypted."
        case .unsupportedCompression(let method): return "Compression method \(method) isn't supported."
        case .decompressionFailed: return "The data could not be decompressed."
        }
    }
}

struct ArchiveEntry: Identifiable {
    let id: Int
    let path: String
    let isDirectory: Bool
    let isSymlink: Bool
    let linkTarget: String?
    let uncompressedSize: Int64
    let compressedSize: Int64?
    let modificationDate: Date?
    let isEncrypted: Bool

    var name: String {
        path.split(separator: "/").last.map(String.init) ?? path
    }

    var fileExtension: String {
        (name as NSString).pathExtension.lowercased()
    }

    var isMacMetadata: Bool {
        path == "__MACOSX" || path.hasPrefix("__MACOSX/") || name == ".DS_Store" || name.hasPrefix("._")
    }
}

struct ArchiveFormat {
    let name: String
    let detail: String?
    let symbol: String

    static func zip(fileExtension ext: String) -> ArchiveFormat {
        switch ext {
        case "jar": return ArchiveFormat(name: "Java Archive", detail: "ZIP", symbol: "cup.and.saucer")
        case "war": return ArchiveFormat(name: "Web Application Archive", detail: "ZIP", symbol: "cup.and.saucer")
        case "ear": return ArchiveFormat(name: "Enterprise Archive", detail: "ZIP", symbol: "cup.and.saucer")
        case "apk": return ArchiveFormat(name: "Android Package", detail: "ZIP", symbol: "shippingbox")
        case "aab": return ArchiveFormat(name: "Android App Bundle", detail: "ZIP", symbol: "shippingbox")
        case "ipa": return ArchiveFormat(name: "iOS App Archive", detail: "ZIP", symbol: "iphone")
        case "xpi": return ArchiveFormat(name: "Firefox Extension", detail: "ZIP", symbol: "puzzlepiece.extension")
        case "crx": return ArchiveFormat(name: "Chrome Extension", detail: "ZIP", symbol: "puzzlepiece.extension")
        case "nupkg": return ArchiveFormat(name: "NuGet Package", detail: "ZIP", symbol: "shippingbox")
        case "whl": return ArchiveFormat(name: "Python Wheel", detail: "ZIP", symbol: "shippingbox")
        case "vsix": return ArchiveFormat(name: "VS Code Extension", detail: "ZIP", symbol: "puzzlepiece.extension")
        case "sketch": return ArchiveFormat(name: "Sketch Document", detail: "ZIP", symbol: "pencil.and.outline")
        case "kmz": return ArchiveFormat(name: "Google Earth Archive", detail: "ZIP", symbol: "globe")
        case "cbz": return ArchiveFormat(name: "Comic Book Archive", detail: "ZIP", symbol: "book")
        default: return ArchiveFormat(name: "ZIP Archive", detail: nil, symbol: "doc.zipper")
        }
    }

    static let tar = ArchiveFormat(name: "TAR Archive", detail: nil, symbol: "archivebox")
    static let tarGzip = ArchiveFormat(name: "TAR Archive", detail: "gzip compressed", symbol: "archivebox")
    static let tarXz = ArchiveFormat(name: "TAR Archive", detail: "xz compressed", symbol: "archivebox")
    static let gzip = ArchiveFormat(name: "gzip File", detail: nil, symbol: "doc.zipper")
    static let xz = ArchiveFormat(name: "xz File", detail: nil, symbol: "doc.zipper")
}

struct ArchiveListing {
    let format: ArchiveFormat
    let entries: [ArchiveEntry]
    let fileSize: Int64
    let isTruncated: Bool
    let comment: String?
    let sizeIsExact: Bool

    var visibleEntries: [ArchiveEntry] {
        entries.filter { !$0.isMacMetadata }
    }

    var hiddenMetadataCount: Int {
        entries.count - visibleEntries.count
    }
}
