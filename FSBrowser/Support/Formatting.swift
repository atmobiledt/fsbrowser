import Foundation
import UniformTypeIdentifiers

enum ByteFormatting {
    static func string(for bytes: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = .useAll
        formatter.countStyle = .file
        return formatter.string(fromByteCount: bytes)
    }
}

enum DateFormatting {
    static func string(for date: Date) -> String {
        date.formatted(date: .abbreviated, time: .shortened)
    }
}

enum POSIXPermissions {
    static func describe(_ value: Int) -> String {
        let mode = value & 0o777
        func triad(_ bits: Int) -> String {
            let read = (bits & 0b100) != 0 ? "r" : "-"
            let write = (bits & 0b010) != 0 ? "w" : "-"
            let execute = (bits & 0b001) != 0 ? "x" : "-"
            return read + write + execute
        }
        let owner = triad((mode >> 6) & 0b111)
        let group = triad((mode >> 3) & 0b111)
        let other = triad(mode & 0b111)
        return String(format: "%03o", mode) + "  " + owner + group + other
    }
}

enum PreviewMode {
    case text
    case image
    case quickLook
    case unavailable
}

enum PreviewClassifier {
    static func mode(typeIdentifier: String?, sample: Data) -> PreviewMode {
        if let type = typeIdentifier.flatMap({ UTType($0) }) {
            if type.conforms(to: .image) { return .image }
            if isTextual(type) { return .text }
            if type.conforms(to: .pdf)
                || type.conforms(to: .movie)
                || type.conforms(to: .video)
                || type.conforms(to: .audio)
                || type.conforms(to: .html)
                || type.conforms(to: .rtf)
                || type.conforms(to: .presentation)
                || type.conforms(to: .spreadsheet) {
                return .quickLook
            }
        }
        if looksLikeUTF8Text(sample) { return .text }
        return .unavailable
    }

    static func decodeText(_ data: Data) -> String? {
        if !data.contains(0), let text = String(data: data, encoding: .utf8) {
            return text
        }
        if data.starts(with: [0xFF, 0xFE]) || data.starts(with: [0xFE, 0xFF]) {
            if let text = String(data: data, encoding: .utf16) { return text }
            if let text = String(data: data, encoding: .utf16LittleEndian) { return text }
        }
        return nil
    }

    static func hexDump(_ data: Data) -> String {
        let bytes = [UInt8](data)
        var lines: [String] = []
        lines.reserveCapacity((bytes.count / 16) + 1)
        var offset = 0
        while offset < bytes.count {
            let lineEnd = min(offset + 16, bytes.count)
            var hexParts: [String] = []
            hexParts.reserveCapacity(16)
            var ascii = ""
            for index in offset..<lineEnd {
                let byte = bytes[index]
                hexParts.append(String(format: "%02X", byte))
                if byte >= 32 && byte < 127, let scalar = UnicodeScalar(UInt32(byte)) {
                    ascii.append(Character(scalar))
                } else {
                    ascii.append(".")
                }
            }
            if hexParts.count > 8 {
                hexParts.insert("", at: 8)
            }
            let hex = hexParts.joined(separator: " ")
            let padded = hex.padding(toLength: 48, withPad: " ", startingAt: 0)
            let offsetText = String(format: "%08X", offset)
            lines.append("\(offsetText)  \(padded)  \(ascii)")
            offset += 16
        }
        if lines.isEmpty {
            return "This file is empty."
        }
        return lines.joined(separator: "\n")
    }

    private static func isTextual(_ type: UTType) -> Bool {
        // RTF is text but a source dump is a poor preview; Quick Look renders it.
        if type.conforms(to: .rtf) { return false }
        return type.conforms(to: .text)
            || type.conforms(to: .plainText)
            || type.conforms(to: .sourceCode)
            || type.conforms(to: .json)
            || type.conforms(to: .xml)
            || type.conforms(to: .propertyList)
            || type.conforms(to: .html)
    }

    private static func looksLikeUTF8Text(_ data: Data) -> Bool {
        guard !data.isEmpty, !data.contains(0) else { return false }
        return String(data: data, encoding: .utf8) != nil
    }
}

extension Error {
    var isUserCancellation: Bool {
        if self is CancellationError { return true }
        let nsError = self as NSError
        if nsError.domain == NSCocoaErrorDomain && nsError.code == NSUserCancelledError {
            return true
        }
        if let underlying = nsError.userInfo[NSUnderlyingErrorKey] as? NSError {
            return underlying.domain == NSCocoaErrorDomain && underlying.code == NSUserCancelledError
        }
        return false
    }
}
