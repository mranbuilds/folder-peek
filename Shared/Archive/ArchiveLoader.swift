import Foundation
import Compression

enum ArchiveLoader {

    static let timeBudget: TimeInterval = 4

    static func load(url: URL) throws -> ArchiveListing {
        let fileSize = Int64((try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0)
        let head = try readHead(url: url, length: 64 * 1024)
        let bytes = ByteView(data: head)
        guard bytes.count >= 4 else { throw ArchiveError.tooSmall }
        let ext = url.pathExtension.lowercased()
        let deadline = Date().addingTimeInterval(timeBudget)

        if bytes.hasPrefix([0x50, 0x4B, 0x03, 0x04]) || bytes.hasPrefix([0x50, 0x4B, 0x05, 0x06]) || bytes.hasPrefix([0x50, 0x4B, 0x30, 0x30]) {
            return try ZIPArchive(url: url).listing(format: .zip(fileExtension: ext))
        }

        if bytes.hasPrefix([0x1F, 0x8B]) {
            guard let header = GzipHeader.parse(bytes) else { throw ArchiveError.corrupted("invalid gzip header") }
            return try loadCompressed(
                url: url,
                fileSize: fileSize,
                offset: Int64(header.headerLength),
                algorithm: .zlib,
                tarFormat: .tarGzip,
                singleFormat: .gzip,
                originalName: header.originalName,
                originalDate: header.modificationDate,
                comment: header.comment,
                knownSize: try gzipTrailerSize(url: url, fileSize: fileSize),
                deadline: deadline
            )
        }

        if bytes.hasPrefix([0xFD, 0x37, 0x7A, 0x58, 0x5A, 0x00]) {
            return try loadCompressed(
                url: url,
                fileSize: fileSize,
                offset: 0,
                algorithm: .lzma,
                tarFormat: .tarXz,
                singleFormat: .xz,
                originalName: nil,
                originalDate: nil,
                comment: nil,
                knownSize: nil,
                deadline: deadline
            )
        }

        if TarReader.looksLikeTar(head) {
            let source = try FileByteSource(url: url)
            let result = try TarReader.read(from: source, deadline: deadline)
            return ArchiveListing(format: .tar, entries: result.entries, fileSize: fileSize,
                                  isTruncated: result.isTruncated, comment: nil, sizeIsExact: true)
        }

        if bytes.hasPrefix([0x42, 0x5A, 0x68]) { throw ArchiveError.unsupportedFormat("bzip2") }
        if bytes.hasPrefix([0x37, 0x7A, 0xBC, 0xAF, 0x27, 0x1C]) { throw ArchiveError.unsupportedFormat("7-Zip") }
        if bytes.hasPrefix([0x52, 0x61, 0x72, 0x21, 0x1A, 0x07]) { throw ArchiveError.unsupportedFormat("RAR") }

        if let archive = try? ZIPArchive(url: url) {
            return archive.listing(format: .zip(fileExtension: ext))
        }
        throw ArchiveError.unrecognizedFormat
    }

    private static func loadCompressed(
        url: URL,
        fileSize: Int64,
        offset: Int64,
        algorithm: Algorithm,
        tarFormat: ArchiveFormat,
        singleFormat: ArchiveFormat,
        originalName: String?,
        originalDate: Date?,
        comment: String?,
        knownSize: Int64?,
        deadline: Date
    ) throws -> ArchiveListing {
        let probe = try DecompressingByteSource(url: url, offset: offset, algorithm: algorithm)
        let firstBlock = try probe.read(512)

        if TarReader.looksLikeTar(firstBlock) {
            let source = try DecompressingByteSource(url: url, offset: offset, algorithm: algorithm)
            let result = try TarReader.read(from: source, deadline: deadline)
            return ArchiveListing(format: tarFormat, entries: result.entries, fileSize: fileSize,
                                  isTruncated: result.isTruncated, comment: comment, sizeIsExact: !result.isTruncated)
        }

        var size = knownSize
        var exact = knownSize != nil
        if size == nil {
            exact = try probe.drain(deadline: deadline)
            size = probe.bytesConsumed
        }

        let name = originalName ?? defaultInnerName(for: url)
        let entry = ArchiveEntry(
            id: 0,
            path: name,
            isDirectory: false,
            isSymlink: false,
            linkTarget: nil,
            uncompressedSize: size ?? 0,
            compressedSize: fileSize,
            modificationDate: originalDate,
            isEncrypted: false
        )
        return ArchiveListing(format: singleFormat, entries: [entry], fileSize: fileSize,
                              isTruncated: false, comment: comment, sizeIsExact: exact)
    }

    private static func defaultInnerName(for url: URL) -> String {
        let name = url.lastPathComponent
        for suffix in [".gz", ".gzip", ".xz", ".z"] where name.lowercased().hasSuffix(suffix) {
            return String(name.dropLast(suffix.count))
        }
        return url.deletingPathExtension().lastPathComponent
    }

    private static func readHead(url: URL, length: Int) throws -> Data {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        return try handle.read(upToCount: length) ?? Data()
    }

    private static func gzipTrailerSize(url: URL, fileSize: Int64) throws -> Int64? {
        guard fileSize >= 18, fileSize < Int64(UInt32.max) else { return nil }
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        try handle.seek(toOffset: UInt64(fileSize - 4))
        guard let tail = try handle.read(upToCount: 4), let value = ByteView(data: tail).u32(0) else { return nil }
        return Int64(value)
    }
}
