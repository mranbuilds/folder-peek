import Foundation
import Compression

protocol ByteSource: AnyObject {
    func read(_ count: Int) throws -> Data
    func skip(_ count: Int64) throws -> Bool
    var bytesConsumed: Int64 { get }
}

final class FileByteSource: ByteSource {
    private let handle: FileHandle
    private let fileSize: Int64
    private(set) var bytesConsumed: Int64 = 0

    init(url: URL, offset: Int64 = 0) throws {
        handle = try FileHandle(forReadingFrom: url)
        fileSize = Int64(try handle.seekToEnd())
        try handle.seek(toOffset: UInt64(offset))
        bytesConsumed = offset
    }

    deinit {
        try? handle.close()
    }

    func read(_ count: Int) throws -> Data {
        guard count > 0 else { return Data() }
        let data = try handle.read(upToCount: count) ?? Data()
        bytesConsumed += Int64(data.count)
        return data
    }

    func skip(_ count: Int64) throws -> Bool {
        let target = bytesConsumed + count
        guard target <= fileSize else {
            bytesConsumed = fileSize
            return false
        }
        try handle.seek(toOffset: UInt64(target))
        bytesConsumed = target
        return true
    }
}

final class DecompressingByteSource: ByteSource {
    private let handle: FileHandle
    private let filter: InputFilter<Data>
    private var buffer = Data()
    private var position = 0
    private var finished = false
    private(set) var bytesConsumed: Int64 = 0

    init(url: URL, offset: Int64, algorithm: Algorithm) throws {
        let handle = try FileHandle(forReadingFrom: url)
        try handle.seek(toOffset: UInt64(offset))
        self.handle = handle
        filter = try InputFilter(.decompress, using: algorithm, bufferCapacity: 256 * 1024) { (length: Int) -> Data? in
            try handle.read(upToCount: length)
        }
    }

    deinit {
        try? handle.close()
    }

    private var available: Int { buffer.count - position }

    private func fill(_ count: Int) throws {
        guard available < count, !finished else { return }
        if position > 0 {
            buffer = buffer.subdata(in: (buffer.startIndex + position)..<buffer.endIndex)
            position = 0
        }
        while buffer.count < count, !finished {
            let wanted = max(count - buffer.count, 256 * 1024)
            if let chunk = try filter.readData(ofLength: wanted), !chunk.isEmpty {
                buffer.append(chunk)
            } else {
                finished = true
            }
        }
    }

    func read(_ count: Int) throws -> Data {
        guard count > 0 else { return Data() }
        try fill(count)
        let length = min(count, available)
        let start = buffer.startIndex + position
        let result = buffer.subdata(in: start..<(start + length))
        position += length
        bytesConsumed += Int64(length)
        return result
    }

    func skip(_ count: Int64) throws -> Bool {
        var remaining = count
        while remaining > 0 {
            if available == 0 {
                try fill(Int(min(remaining, 1024 * 1024)))
                if available == 0 { return false }
            }
            let length = Int(min(Int64(available), remaining))
            position += length
            remaining -= Int64(length)
            bytesConsumed += Int64(length)
        }
        return true
    }

    func drain(deadline: Date) throws -> Bool {
        while Date() < deadline {
            if available == 0 {
                try fill(1024 * 1024)
                if available == 0 { return true }
            }
            bytesConsumed += Int64(available)
            position = buffer.count
        }
        return finished && available == 0
    }
}

struct GzipHeader {
    let headerLength: Int
    let originalName: String?
    let modificationDate: Date?
    let comment: String?

    static func parse(_ bytes: ByteView) -> GzipHeader? {
        guard bytes.hasPrefix([0x1F, 0x8B]), bytes.u8(2) == 8, let flags = bytes.u8(3) else { return nil }
        let mtime = bytes.u32(4) ?? 0
        var cursor = 10
        if flags & 0x04 != 0 {
            guard let extraLength = bytes.u16(cursor) else { return nil }
            cursor += 2 + Int(extraLength)
        }
        var name: String?
        if flags & 0x08 != 0 {
            let start = cursor
            while let byte = bytes.u8(cursor), byte != 0 { cursor += 1 }
            name = bytes.bytes(start, cursor - start).map(TextDecoding.cString)
            cursor += 1
        }
        var comment: String?
        if flags & 0x10 != 0 {
            let start = cursor
            while let byte = bytes.u8(cursor), byte != 0 { cursor += 1 }
            comment = bytes.bytes(start, cursor - start).map(TextDecoding.cString)
            cursor += 1
        }
        if flags & 0x02 != 0 { cursor += 2 }
        guard cursor <= bytes.count else { return nil }
        return GzipHeader(
            headerLength: cursor,
            originalName: name?.isEmpty == false ? name : nil,
            modificationDate: mtime > 0 ? Date(timeIntervalSince1970: TimeInterval(mtime)) : nil,
            comment: comment?.isEmpty == false ? comment : nil
        )
    }
}
