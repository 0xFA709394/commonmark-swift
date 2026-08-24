/// Functions for finding characters in strings or checking characters.
///
/// 移植自 org.commonmark.text.Characters。Java 的 `int codePoint` 参数对应 Swift 的
/// `Character`(取第一个 Unicode scalar 判定,等价 Java 只看第一个 code point 的行为);
/// `CharSequence` 参数对应 `CharSequenceLike`(String/BlockContent)。
public enum Characters {

    public static func find<S: CharSequenceLike>(_ c: Character, _ s: S, _ startIndex: Int) -> Int {
        let length = s.utf16Count
        precondition(
            startIndex >= 0 && startIndex <= length,
            "startIndex \(startIndex) out of range, length: \(length)")
        for i in startIndex..<length {
            if s.charAt(i) == c {
                return i
            }
        }
        return -1
    }

    public static func findLineBreak<S: CharSequenceLike>(_ s: S, _ startIndex: Int) -> Int {
        let length = s.utf16Count
        precondition(
            startIndex >= 0 && startIndex <= length,
            "startIndex \(startIndex) out of range, length: \(length)")
        for i in startIndex..<length {
            switch s.charAt(i) {
            case "\n", "\r":
                return i
            default:
                break
            }
        }
        return -1
    }

    /// See [blank line](https://spec.commonmark.org/0.31.2/#blank-line)
    public static func isBlank<S: CharSequenceLike>(_ s: S) -> Bool {
        skipSpaceTab(s, 0, s.utf16Count) == s.utf16Count
    }

    public static func hasNonSpace<S: CharSequenceLike>(_ s: S) -> Bool {
        let length = s.utf16Count
        let skipped = skip(" ", s, 0, length)
        return skipped != length
    }

    public static func isLetter<S: CharSequenceLike>(_ s: S, _ index: Int) -> Bool {
        isLetterCodePoint(s.charAt(index))
    }

    /// 等价 Java `Character.isLetter(codePoint)`
    public static func isLetterCodePoint(_ c: Character) -> Bool {
        guard let scalar = c.unicodeScalars.first else { return false }
        switch scalar.properties.generalCategory {
        case .lowercaseLetter, .uppercaseLetter, .titlecaseLetter, .modifierLetter, .otherLetter:
            return true
        default:
            return false
        }
    }

    public static func isSpaceOrTab<S: CharSequenceLike>(_ s: S, _ index: Int) -> Bool {
        if index < s.utf16Count {
            switch s.charAt(index) {
            case " ", "\t":
                return true
            default:
                break
            }
        }
        return false
    }

    /// See [Unicode punctuation character](https://spec.commonmark.org/0.31.2/#unicode-punctuation-character)
    ///
    /// 对应 Java `Character.getType(codePoint)` 的 P*/S* 类别 + ASCII 特殊清单。
    public static func isPunctuationCodePoint(_ c: Character) -> Bool {
        guard let scalar = c.unicodeScalars.first else { return false }
        switch scalar.properties.generalCategory {
        // General category "P" (punctuation)
        case .dashPunctuation, .openPunctuation, .closePunctuation, .connectorPunctuation,
            .otherPunctuation, .initialPunctuation, .finalPunctuation,
            // General category "S" (symbol)
            .mathSymbol, .currencySymbol, .modifierSymbol, .otherSymbol:
            return true
        default:
            switch c {
            case "$", "+", "<", "=", ">", "^", "`", "|", "~":
                return true
            default:
                return false
            }
        }
    }

    /// Check whether the provided code point is a Unicode whitespace character as defined in
    /// the spec.
    ///
    /// See [Unicode whitespace character](https://spec.commonmark.org/0.31.2/#unicode-whitespace-character)
    public static func isWhitespaceCodePoint(_ c: Character) -> Bool {
        switch c {
        case " ", "\t", "\n", "\u{C}", "\r":
            return true
        default:
            guard let scalar = c.unicodeScalars.first else { return false }
            return scalar.properties.generalCategory == .spaceSeparator
        }
    }

    public static func skip<S: CharSequenceLike>(_ skip: Character, _ s: S, _ startIndex: Int, _ endIndex: Int) -> Int {
        // startIndex > endIndex 时 stdlib Range 会以无意义错误信息崩溃;此处显式契约
        // (Java 对应实现循环不执行、正常返回)。
        precondition(
            startIndex >= 0 && startIndex <= endIndex && endIndex <= s.utf16Count,
            "invalid range [\(startIndex), \(endIndex)), length: \(s.utf16Count)")
        for i in startIndex..<endIndex {
            if s.charAt(i) != skip {
                return i
            }
        }
        return endIndex
    }

    public static func skipBackwards<S: CharSequenceLike>(_ skip: Character, _ s: S, _ startIndex: Int, _ lastIndex: Int) -> Int {
        if startIndex < lastIndex { return lastIndex - 1 }
        for i in stride(from: startIndex, through: lastIndex, by: -1) {
            if s.charAt(i) != skip {
                return i
            }
        }
        return lastIndex - 1
    }

    public static func skipSpaceTab<S: CharSequenceLike>(_ s: S, _ startIndex: Int, _ endIndex: Int) -> Int {
        precondition(
            startIndex >= 0 && startIndex <= endIndex && endIndex <= s.utf16Count,
            "invalid range [\(startIndex), \(endIndex)), length: \(s.utf16Count)")
        for i in startIndex..<endIndex {
            switch s.charAt(i) {
            case " ", "\t":
                break
            default:
                return i
            }
        }
        return endIndex
    }

    public static func skipSpaceTabBackwards<S: CharSequenceLike>(_ s: S, _ startIndex: Int, _ lastIndex: Int) -> Int {
        if startIndex < lastIndex { return lastIndex - 1 }
        for i in stride(from: startIndex, through: lastIndex, by: -1) {
            switch s.charAt(i) {
            case " ", "\t":
                break
            default:
                return i
            }
        }
        return lastIndex - 1
    }
}
