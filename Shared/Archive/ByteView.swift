import Foundation

struct ByteView {
    let data: Data

    var count: Int { data.count }

    func u8(_ offset: Int) -> UInt8? {
        guard offset >= 0, offset < count else { return nil }
        return data[data.startIndex + offset]
    }

    func u16(_ offset: Int) -> UInt16? {
        guard offset >= 0, offset + 2 <= count else { return nil }
        return UInt16(littleEndian: data.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: offset, as: UInt16.self) })
    }

    func u32(_ offset: Int) -> UInt32? {
        guard offset >= 0, offset + 4 <= count else { return nil }
        return UInt32(littleEndian: data.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: offset, as: UInt32.self) })
    }

    func u64(_ offset: Int) -> UInt64? {
        guard offset >= 0, offset + 8 <= count else { return nil }
        return UInt64(littleEndian: data.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: offset, as: UInt64.self) })
    }

    func u32BigEndian(_ offset: Int) -> UInt32? {
        guard offset >= 0, offset + 4 <= count else { return nil }
        return UInt32(bigEndian: data.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: offset, as: UInt32.self) })
    }

    func bytes(_ offset: Int, _ length: Int) -> Data? {
        guard offset >= 0, length >= 0, offset + length <= count else { return nil }
        let start = data.startIndex + offset
        return data.subdata(in: start..<(start + length))
    }

    func hasPrefix(_ signature: [UInt8], at offset: Int = 0) -> Bool {
        guard offset >= 0, offset + signature.count <= count else { return false }
        for (index, byte) in signature.enumerated() where data[data.startIndex + offset + index] != byte {
            return false
        }
        return true
    }
}

enum TextDecoding {
    static let cp437 = String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(CFStringEncodings.dosLatinUS.rawValue)))

    static func decodeName(_ data: Data, isUTF8: Bool) -> String {
        if let text = String(data: data, encoding: .utf8) { return text }
        if !isUTF8, let text = String(data: data, encoding: cp437) { return text }
        return String(decoding: data, as: UTF8.self)
    }

    static func cString(_ data: Data) -> String {
        let trimmed = data.prefix { $0 != 0 }
        return String(data: trimmed, encoding: .utf8) ?? String(data: trimmed, encoding: .isoLatin1) ?? ""
    }
}
