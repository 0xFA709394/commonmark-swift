import Foundation

/// 移植自 org.commonmark.internal.util.Escaping
///
/// 正则全部用 NSRegularExpression 保持 Java 语义(NSRegularExpression 与 Java 一样基于
/// UTF-16 码元,NSRange 与我们的 UTF-16 偏移语义直接对齐)。原始 Java pattern 见注释。
enum Escaping {

    /// Java: "[!\"#$%&'()*+,./:;<=>?@\\[\\\\\\]^_`{|}~-]"
    static let escapable = "[!\"#$%&'()*+,./:;<=>?@\\[\\\\\\]^_`{|}~-]"

    /// Java: "&(?:#x[a-f0-9]{1,6}|#[0-9]{1,7}|[a-z][a-z0-9]{1,31});"
    static let entity = "&(?:#x[a-f0-9]{1,6}|#[0-9]{1,7}|[a-z][a-z0-9]{1,31});"

    /// Java: "[\\\\&]"
    private static let backslashOrAmp = try! NSRegularExpression(pattern: "[\\\\&]")

    /// Java: "\\\\" + ESCAPABLE + '|' + ENTITY, CASE_INSENSITIVE
    private static let entityOrEscapedChar = try! NSRegularExpression(
        pattern: "\\\\" + escapable + "|" + entity, options: [.caseInsensitive])

    // From RFC 3986 (see "reserved", "unreserved") except don't escape '[' or ']' to be
    // compatible with JS encodeURI
    /// Java: "(%[a-fA-F0-9]{0,2}|[^:/?#@!$&'()*+,;=a-zA-Z0-9\\-._~])"
    private static let escapeInUri = try! NSRegularExpression(
        pattern: "(%[a-fA-F0-9]{0,2}|[^:/?#@!$&'()*+,;=a-zA-Z0-9\\-._~])")

    private static let hexDigits: [Character] = [
        "0", "1", "2", "3", "4", "5", "6", "7", "8", "9", "A", "B", "C", "D", "E", "F",
    ]

    /// Java: "[ \t\r\n]+"
    private static let whitespace = try! NSRegularExpression(pattern: "[ \t\r\n]+")

    static func escapeHtml(_ input: String) -> String {
        // Avoid building a new string in the majority of cases (nothing to escape)
        var sb: String? = nil

        // 按 UTF-16 码元遍历、以区间切片拷贝(而非逐字符 append):
        // charAt 对代理对后半偏移返回完整标量,逐字符 append 会把非 BMP 字符输出两次。
        let utf16 = input.utf16
        var lastCopiedOffset = 0
        var offset = 0
        var idx = utf16.startIndex
        while idx < utf16.endIndex {
            let unit = utf16[idx]
            // 可转义字符均为 ASCII(单码元);代理区码元不会命中以下分支
            let replacement: String
            switch unit {
            case 0x26:  // &
                replacement = "&amp;"
            case 0x3C:  // <
                replacement = "&lt;"
            case 0x3E:  // >
                replacement = "&gt;"
            case 0x22:  // "
                replacement = "&quot;"
            default:
                idx = utf16.index(after: idx)
                offset += 1
                continue
            }
            if sb == nil {
                sb = ""
            }
            if offset > lastCopiedOffset {
                sb! += input.utf16Substring(from: lastCopiedOffset, to: offset)
            }
            sb! += replacement
            idx = utf16.index(after: idx)
            offset += 1
            lastCopiedOffset = offset
        }

        guard var result = sb else {
            return input
        }
        if lastCopiedOffset < offset {
            result += input.utf16Substring(from: lastCopiedOffset, to: offset)
        }
        return result
    }

    /// Replace entities and backslash escapes with literal characters.
    static func unescapeString(_ s: String) -> String {
        if backslashOrAmp.firstMatch(in: s, range: NSRange(location: 0, length: s.utf16Count)) != nil {
            return replaceAll(entityOrEscapedChar, s) { input in
                if input.hasPrefix("\\") {
                    return String(input.dropFirst())
                } else {
                    return Html5Entities.entityToString(input)
                }
            }
        } else {
            return s
        }
    }

    static func percentEncodeUrl(_ s: String) -> String {
        replaceAll(escapeInUri, s) { input in
            if input.hasPrefix("%") {
                if input.utf16Count == 3 {
                    // Already percent-encoded, preserve
                    return input
                } else {
                    // %25 is the percent-encoding for %
                    return "%25" + String(input.dropFirst())
                }
            } else {
                var result = ""
                for byte in input.utf8 {
                    result.append("%")
                    result.append(hexDigits[Int(byte >> 4) & 0xF])
                    result.append(hexDigits[Int(byte & 0xF)])
                }
                return result
            }
        }
    }

    static func normalizeLabelContent(_ input: String) -> String {
        let trimmed = trim(input)

        // This is necessary to correctly case fold "ẞ" (LATIN CAPITAL LETTER SHARP S) to "SS":
        // "ẞ".lowercased() -> "ß" (LATIN SMALL LETTER SHARP S)
        // "ß".uppercased()  -> "SS"
        let caseFolded = trimmed.lowercased().uppercased()

        return whitespace.stringByReplacingMatches(
            in: caseFolded,
            range: NSRange(location: 0, length: caseFolded.utf16Count),
            withTemplate: " ")
    }

    /// 对应 Java `String.trim()`:移除两端码元值 <= U+0020 的字符(注意不是全部 Unicode 空白)。
    static func trim(_ s: String) -> String {
        var start = 0
        var end = s.utf16Count
        while start < end && isTrimChar(s.charAt(start)) { start += 1 }
        while end > start && isTrimChar(s.charAt(end - 1)) { end -= 1 }
        return s.utf16Substring(from: start, to: end)
    }

    private static func isTrimChar(_ c: Character) -> Bool {
        guard let scalar = c.unicodeScalars.first, c.unicodeScalars.count == 1 else { return false }
        return scalar.value <= 0x20
    }

    private static func replaceAll(
        _ regex: NSRegularExpression, _ s: String, _ replacer: (String) -> String
    ) -> String {
        let matches = regex.matches(in: s, range: NSRange(location: 0, length: s.utf16Count))
        guard !matches.isEmpty else { return s }

        var sb = ""
        var lastEnd = 0
        for match in matches {
            let range = match.range
            sb += s.utf16Substring(from: lastEnd, to: range.location)
            sb += replacer(s.utf16Substring(from: range.location, to: range.location + range.length))
            lastEnd = range.location + range.length
        }

        if lastEnd != s.utf16Count {
            sb += s.utf16Substring(from: lastEnd, to: s.utf16Count)
        }
        return sb
    }
}
