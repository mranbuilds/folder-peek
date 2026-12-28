import Foundation

enum TarReader {

    struct Result {
        let entries: [ArchiveEntry]
        let isTruncated: Bool
    }

    static func looksLikeTar(_ header: Data) -> Bool {
        let bytes = ByteView(data: header)
        guard bytes.count >= 512 else { return false }
        if bytes.hasPrefix(Array("ustar".utf8), at: 257) { return true }
        return checksumMatches(bytes)
    }

    static func read(from source: ByteSource, maxEntries: Int = 200_000, deadline: Date) throws -> Result {
        var entries: [ArchiveEntry] = []
        var pendingLongName: String?
        var pendingLongLink: String?
        var pendingPax: [String: String] = [:]
        var globalPax: [String: String] = [:]
        var zeroBlocks = 0
        var truncated = false
        var first = true

        while true {
            if entries.count >= maxEntries || Date() > deadline {
                truncated = true
                break
            }
            let block = try source.read(512)
            if block.count < 512 { break }
            let bytes = ByteView(data: block)

            if block.allSatisfy({ $0 == 0 }) {
                zeroBlocks += 1
                if zeroBlocks >= 2 { break }
                continue
            }
            zeroBlocks = 0

            if first {
                guard checksumMatches(bytes) else { throw ArchiveError.corrupted("not a TAR archive") }
                first = false
            }

            let type = bytes.u8(156) ?? 0
            let size = parseNumber(bytes, 124, 12) ?? 0
            let padded = (size + 511) / 512 * 512

            switch type {
            case UInt8(ascii: "L"), UInt8(ascii: "K"):
                let payload = try source.read(Int(min(size, 1 << 20)))
                _ = try source.skip(padded - Int64(payload.count))
                let text = TextDecoding.cString(payload)
                if type == UInt8(ascii: "L") { pendingLongName = text } else { pendingLongLink = text }
                continue
            case UInt8(ascii: "x"), UInt8(ascii: "g"):
                let payload = try source.read(Int(min(size, 4 << 20)))
                _ = try source.skip(padded - Int64(payload.count))
                let records = parsePax(payload)
                if type == UInt8(ascii: "x") {
                    pendingPax.merge(records) { $1 }
                } else {
                    globalPax.merge(records) { $1 }
                }
                continue
            default:
                break
            }

            var name = field(bytes, 0, 100)
            let isUstar = bytes.hasPrefix(Array("ustar".utf8), at: 257)
            if isUstar {
                let prefix = field(bytes, 345, 155)
                if !prefix.isEmpty { name = prefix + "/" + name }
            }
            var linkName = field(bytes, 157, 100)
            var entrySize = size
            var mtime = parseNumber(bytes, 136, 12).map { Date(timeIntervalSince1970: TimeInterval($0)) }

            let pax = globalPax.merging(pendingPax) { $1 }
            if let path = pax["path"] { name = path }
            if let link = pax["linkpath"] { linkName = link }
            if let paxSize = pax["size"].flatMap(Int64.init) { entrySize = paxSize }
            if let paxTime = pax["mtime"].flatMap(Double.init) { mtime = Date(timeIntervalSince1970: paxTime) }
            if let longName = pendingLongName { name = longName }
            if let longLink = pendingLongLink { linkName = longLink }
            pendingLongName = nil
            pendingLongLink = nil
            pendingPax = [:]

            let isDirectory = type == UInt8(ascii: "5") || (type == 0 || type == UInt8(ascii: "0")) && name.hasSuffix("/")
            let isSymlink = type == UInt8(ascii: "2")
            let isHardLink = type == UInt8(ascii: "1")
            let hasData = !(isDirectory || isSymlink || isHardLink || type == UInt8(ascii: "3") || type == UInt8(ascii: "4") || type == UInt8(ascii: "6"))
            let dataSize = hasData ? entrySize : 0

            let normalized = ZIPArchive.normalize(name)
            if !normalized.isEmpty {
                entries.append(ArchiveEntry(
                    id: entries.count,
                    path: normalized,
                    isDirectory: isDirectory,
                    isSymlink: isSymlink || isHardLink,
                    linkTarget: (isSymlink || isHardLink) && !linkName.isEmpty ? linkName : nil,
                    uncompressedSize: dataSize,
                    compressedSize: nil,
                    modificationDate: mtime,
                    isEncrypted: false
                ))
            }

            let skipBytes = hasData || type == UInt8(ascii: "D") ? (entrySize + 511) / 512 * 512 : 0
            if skipBytes > 0, try !source.skip(skipBytes) {
                truncated = true
                break
            }
        }

        return Result(entries: entries, isTruncated: truncated)
    }

    private static func field(_ bytes: ByteView, _ offset: Int, _ length: Int) -> String {
        guard let data = bytes.bytes(offset, length) else { return "" }
        return TextDecoding.cString(data)
    }

    private static func parseNumber(_ bytes: ByteView, _ offset: Int, _ length: Int) -> Int64? {
        guard let data = bytes.bytes(offset, length), let firstByte = data.first else { return nil }
        if firstByte & 0x80 != 0 {
            var value: Int64 = Int64(firstByte & 0x7F)
            for byte in data.dropFirst() {
                value = (value << 8) | Int64(byte)
            }
            return value
        }
        let text = TextDecoding.cString(data).trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return 0 }
        return Int64(text, radix: 8)
    }

    private static func checksumMatches(_ bytes: ByteView) -> Bool {
        guard let stored = parseNumber(bytes, 148, 8), let block = bytes.bytes(0, 512) else { return false }
        var unsigned: Int64 = 0
        var signed: Int64 = 0
        for (index, byte) in block.enumerated() {
            let value: UInt8 = (148..<156).contains(index) ? 0x20 : byte
            unsigned += Int64(value)
            signed += Int64(Int8(bitPattern: value))
        }
        return stored == unsigned || stored == signed
    }

    private static func parsePax(_ data: Data) -> [String: String] {
        var result: [String: String] = [:]
        var cursor = data.startIndex
        while cursor < data.endIndex {
            guard let space = data[cursor...].firstIndex(of: 0x20),
                  let lengthText = String(data: data[cursor..<space], encoding: .utf8),
                  let length = Int(lengthText), length > 0
            else { break }
            let recordEnd = min(data.endIndex, cursor + length)
            let body = data[(space + 1)..<recordEnd]
            if let text = String(data: body, encoding: .utf8) {
                let trimmed = text.hasSuffix("\n") ? String(text.dropLast()) : text
                if let equals = trimmed.firstIndex(of: "=") {
                    result[String(trimmed[..<equals])] = String(trimmed[trimmed.index(after: equals)...])
                }
            }
            cursor = recordEnd
        }
        return result
    }
}
