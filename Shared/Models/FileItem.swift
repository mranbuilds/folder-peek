import Foundation
import UniformTypeIdentifiers

struct FileItem: Identifiable {
    let id = UUID()
    let name: String
    let url: URL?
    let isDirectory: Bool
    let size: Int64
    let modificationDate: Date
    let typeIdentifier: String

    var fileExtension: String {
        (name as NSString).pathExtension.lowercased()
    }

    var utType: UTType? {
        UTType(typeIdentifier)
    }

    var kindDescription: String {
        if isDirectory, utType?.conforms(to: .package) != true { return "Folder" }
        if let ut = utType, let description = ut.localizedDescription {
            return description
        }
        if !fileExtension.isEmpty {
            return ".\(fileExtension) file"
        }
        return "Document"
    }

    var iconSystemName: String {
        FileItem.iconSystemName(forExtension: fileExtension, isDirectory: isDirectory)
    }

    static func iconSystemName(forExtension ext: String, isDirectory: Bool) -> String {
        if isDirectory { return "folder.fill" }
        switch ext {
        case "swift", "py", "js", "ts", "rb", "go", "rs", "c", "cpp", "h", "m", "java", "kt", "cs":
            return "chevron.left.forwardslash.chevron.right"
        case "json", "xml", "yaml", "yml", "toml", "plist":
            return "doc.text"
        case "md", "markdown", "txt", "rtf", "tex", "bib":
            return "doc.richtext"
        case "html", "htm", "css", "xhtml":
            return "globe"
        case "jpg", "jpeg", "png", "gif", "svg", "webp", "heic", "tiff", "bmp", "ico":
            return "photo"
        case "mp4", "mov", "avi", "mkv", "wmv", "flv", "webm":
            return "film"
        case "mp3", "wav", "aac", "flac", "ogg", "m4a", "wma":
            return "music.note"
        case "pdf":
            return "doc.text.fill"
        case "zip", "tar", "gz", "tgz", "xz", "txz", "rar", "7z", "bz2", "jar":
            return "doc.zipper"
        case "app", "dmg", "pkg":
            return "app.gift"
        case "sh", "bash", "zsh", "fish":
            return "terminal"
        case "epub":
            return "book.closed"
        default:
            return "doc"
        }
    }

    private static let sizeFormatter: ByteCountFormatter = {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        formatter.allowedUnits = [.useBytes, .useKB, .useMB, .useGB, .useTB]
        return formatter
    }()

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter
    }()

    static func formattedSize(_ bytes: Int64) -> String {
        sizeFormatter.string(fromByteCount: bytes)
    }

    static func formattedDate(_ date: Date) -> String {
        guard date != .distantPast else { return "--" }
        return dateFormatter.string(from: date)
    }
}
