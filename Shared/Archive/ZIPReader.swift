import Foundation
import Compression

struct ZIPRecord {
    let path: String
    let isDirectory: Bool
    let isSymlink: Bool
    let compressedSize: UInt64
    let uncompressedSize: UInt64
    let localHeaderOffset: UInt64
    let method: UInt16
    let flags: UInt16
    let crc32: UInt32
    let modificationDate: Date?

    var isEncrypted: Bool { flags & 0x0001 != 0 }
}

final class ZIPArchive {
    let records: [ZIPRecord]
    let comment: String?
    let isTruncated: Bool
    let fileSize: Int64

    private let bytes: ByteView
    private let baseOffset: Int
    private var index: [String: Int] = [:]

    static let maxEntries = 200_000

    convenience init(url: URL) throws {
        let data = try Data(contentsOf: url, options: .alwaysMapped)
        try self.init(data: data)
    }

    init(data: Data) throws {
        let bytes = ByteView(data: data)
        self.bytes = bytes
        self.fileSize = Int64(data.count)
        guard bytes.count >= 22 else { throw ArchiveError.tooSmall }

        guard let eocd = ZIPArchive.findEndOfCentralDirectory(bytes) else {
            throw ArchiveError.corrupted("end of central directory not found")
        }

        var entryCount = UInt64(bytes.u16(eocd + 10) ?? 0)
        var directorySize = UInt64(bytes.u32(eocd + 12) ?? 0)
        var directoryOffset = UInt64(bytes.u32(eocd + 16) ?? 0)
        var eocdForBase = eocd
        let commentLength = Int(bytes.u16(eocd + 20) ?? 0)
        let commentData = bytes.bytes(eocd + 22, min(commentLength, bytes.count - eocd - 22))
        if let commentData, !commentData.isEmpty {
            comment = TextDecoding.decodeName(commentData, isUTF8: false)
        } else {
            comment = nil
        }

        if eocd >= 20, bytes.u32(eocd - 20) == 0x07064b50,
           let zip64Offset = bytes.u64(eocd - 20 + 8),
           zip64Offset < UInt64(bytes.count),
           bytes.u32(Int(zip64Offset)) == 0x06064b50 {
            let record = Int(zip64Offset)
            entryCount = bytes.u64(record + 32) ?? entryCount
            directorySize = bytes.u64(record + 40) ?? directorySize
            directoryOffset = bytes.u64(record + 48) ?? directoryOffset
            eocdForBase = record
        }

        var base = 0
        if directoryOffset >= UInt64(bytes.count) || bytes.u32(Int(directoryOffset)) != 0x02014b50 {
            let computed = Int64(eocdForBase) - Int64(directorySize) - Int64(directoryOffset)
            if computed > 0, bytes.u32(Int(computed) + Int(directoryOffset)) == 0x02014b50 {
                base = Int(computed)
            } else if entryCount > 0 {
                throw ArchiveError.corrupted("central directory not found")
            }
        }
        baseOffset = base

        var records: [ZIPRecord] = []
        records.reserveCapacity(Int(min(entryCount, UInt64(ZIPArchive.maxEntries))))
        var offset = base + Int(directoryOffset)
        var truncated = false

        while records.count < Int(min(entryCount, UInt64(Int.max))) {
            if records.count >= ZIPArchive.maxEntries {
                truncated = true
                break
            }
            guard bytes.u32(offset) == 0x02014b50,
                  let versionMadeBy = bytes.u16(offset + 4),
                  let flags = bytes.u16(offset + 8),
                  let method = bytes.u16(offset + 10),
                  let modTime = bytes.u16(offset + 12),
                  let modDate = bytes.u16(offset + 14),
                  let crc = bytes.u32(offset + 16),
                  let compressed32 = bytes.u32(offset + 20),
                  let uncompressed32 = bytes.u32(offset + 24),
                  let nameLength = bytes.u16(offset + 28).map(Int.init),
                  let extraLength = bytes.u16(offset + 30).map(Int.init),
                  let entryCommentLength = bytes.u16(offset + 32).map(Int.init),
                  let externalAttributes = bytes.u32(offset + 38),
                  let localOffset32 = bytes.u32(offset + 42),
                  let nameData = bytes.bytes(offset + 46, nameLength)
            else {
                truncated = UInt64(records.count) < entryCount
                break
            }

            var compressed = UInt64(compressed32)
            var uncompressed = UInt64(uncompressed32)
            var localOffset = UInt64(localOffset32)
            var name = TextDecoding.decodeName(nameData, isUTF8: flags & 0x0800 != 0)
            var date = ZIPArchive.dosDate(date: modDate, time: modTime)

            var extraCursor = offset + 46 + nameLength
            let extraEnd = extraCursor + extraLength
            while extraCursor + 4 <= extraEnd,
                  let tag = bytes.u16(extraCursor),
                  let size = bytes.u16(extraCursor + 2).map(Int.init) {
                let body = extraCursor + 4
                guard body + size <= extraEnd else { break }
                switch tag {
                case 0x0001:
                    var cursor = body
                    if uncompressed32 == 0xFFFFFFFF, let value = bytes.u64(cursor), cursor + 8 <= body + size {
                        uncompressed = value
                        cursor += 8
                    }
                    if compressed32 == 0xFFFFFFFF, let value = bytes.u64(cursor), cursor + 8 <= body + size {
                        compressed = value
                        cursor += 8
                    }
                    if localOffset32 == 0xFFFFFFFF, let value = bytes.u64(cursor), cursor + 8 <= body + size {
                        localOffset = value
                    }
                case 0x7075:
                    if size > 5, bytes.u8(body) == 1,
                       let unicode = bytes.bytes(body + 5, size - 5),
                       let text = String(data: unicode, encoding: .utf8) {
                        name = text
                    }
                case 0x5455:
                    if size >= 5, let flagsByte = bytes.u8(body), flagsByte & 0x01 != 0,
                       let seconds = bytes.u32(body + 1) {
                        date = Date(timeIntervalSince1970: TimeInterval(Int32(bitPattern: seconds)))
                    }
                default:
                    break
                }
                extraCursor = body + size
            }

            let hostSystem = versionMadeBy >> 8
            let unixMode = hostSystem == 3 ? UInt16(truncatingIfNeeded: externalAttributes >> 16) : 0
            let isSymlink = unixMode & 0xF000 == 0xA000
            let isDirectory = name.hasSuffix("/") || unixMode & 0xF000 == 0x4000 || (externalAttributes & 0x10 != 0 && uncompressed == 0 && hostSystem == 0)

            records.append(ZIPRecord(
                path: name,
                isDirectory: isDirectory,
                isSymlink: isSymlink,
                compressedSize: compressed,
                uncompressedSize: uncompressed,
                localHeaderOffset: localOffset,
                method: method,
                flags: flags,
                crc32: crc,
                modificationDate: date
            ))

            offset = extraEnd + entryCommentLength
        }

        self.records = records
        self.isTruncated = truncated
        for (position, record) in records.enumerated() {
            index[ZIPArchive.normalize(record.path)] = position
        }
    }

    func record(named path: String) -> ZIPRecord? {
        let key = ZIPArchive.normalize(path)
        if let position = index[key] { return records[position] }
        let lowered = key.lowercased()
        return records.first { ZIPArchive.normalize($0.path).lowercased() == lowered }
    }

    func contains(_ path: String) -> Bool {
        record(named: path) != nil
    }

    func extract(_ path: String, maxSize: Int = 64 * 1024 * 1024) throws -> Data {
        guard let record = record(named: path) else { throw ArchiveError.entryNotFound(path) }
        return try extract(record, maxSize: maxSize)
    }

    func extract(_ record: ZIPRecord, maxSize: Int = 64 * 1024 * 1024) throws -> Data {
        guard !record.isEncrypted else { throw ArchiveError.encryptedEntry(record.path) }
        guard record.uncompressedSize <= UInt64(maxSize), record.compressedSize <= UInt64(Int.max) else {
            throw ArchiveError.entryTooLarge(record.path)
        }
        let header = baseOffset + Int(record.localHeaderOffset)
        guard bytes.u32(header) == 0x04034b50,
              let nameLength = bytes.u16(header + 26).map(Int.init),
              let extraLength = bytes.u16(header + 28).map(Int.init)
        else { throw ArchiveError.corrupted("local header for \(record.path)") }

        let start = header + 30 + nameLength + extraLength
        guard let payload = bytes.bytes(start, Int(record.compressedSize)) else {
            throw ArchiveError.corrupted("data for \(record.path)")
        }

        switch record.method {
        case 0:
            return payload
        case 8:
            return try Inflater.inflateRaw(payload, expectedSize: Int(record.uncompressedSize))
        default:
            throw ArchiveError.unsupportedCompression(record.method)
        }
    }

    func listing(format: ArchiveFormat) -> ArchiveListing {
        let entries = records.enumerated().map { position, record in
            ArchiveEntry(
                id: position,
                path: ZIPArchive.normalize(record.path),
                isDirectory: record.isDirectory,
                isSymlink: record.isSymlink,
                linkTarget: nil,
                uncompressedSize: Int64(clamping: record.uncompressedSize),
                compressedSize: Int64(clamping: record.compressedSize),
                modificationDate: record.modificationDate,
                isEncrypted: record.isEncrypted
            )
        }
        return ArchiveListing(
            format: format,
            entries: entries,
            fileSize: fileSize,
            isTruncated: isTruncated,
            comment: comment,
            sizeIsExact: true
        )
    }

    static func normalize(_ path: String) -> String {
        var value = path.replacingOccurrences(of: "\\", with: "/")
        while value.hasPrefix("./") { value.removeFirst(2) }
        while value.hasPrefix("/") { value.removeFirst() }
        while value.hasSuffix("/") { value.removeLast() }
        return value
    }

    private static func findEndOfCentralDirectory(_ bytes: ByteView) -> Int? {
        let minimum = 22
        let searchLength = min(bytes.count - minimum, 65_535)
        guard searchLength >= 0 else { return nil }
        for back in 0...searchLength {
            let offset = bytes.count - minimum - back
            if bytes.u32(offset) == 0x06054b50 {
                return offset
            }
        }
        return nil
    }

    private static func dosDate(date: UInt16, time: UInt16) -> Date? {
        guard date != 0 else { return nil }
        var components = DateComponents()
        components.year = Int((date >> 9) & 0x7F) + 1980
        components.month = max(1, Int((date >> 5) & 0x0F))
        components.day = max(1, Int(date & 0x1F))
        components.hour = Int((time >> 11) & 0x1F)
        components.minute = Int((time >> 5) & 0x3F)
        components.second = Int((time & 0x1F) * 2)
        return Calendar.current.date(from: components)
    }
}

enum Inflater {
    static func inflateRaw(_ input: Data, expectedSize: Int) throws -> Data {
        guard expectedSize > 0 else { return Data() }
        guard !input.isEmpty else { throw ArchiveError.decompressionFailed }
        var output = Data(count: expectedSize)
        let written = output.withUnsafeMutableBytes { (destination: UnsafeMutableRawBufferPointer) -> Int in
            input.withUnsafeBytes { (source: UnsafeRawBufferPointer) -> Int in
                guard let dst = destination.bindMemory(to: UInt8.self).baseAddress,
                      let src = source.bindMemory(to: UInt8.self).baseAddress else { return 0 }
                return compression_decode_buffer(dst, expectedSize, src, input.count, nil, COMPRESSION_ZLIB)
            }
        }
        guard written > 0 else { throw ArchiveError.decompressionFailed }
        if written < expectedSize { output.count = written }
        return output
    }
}
