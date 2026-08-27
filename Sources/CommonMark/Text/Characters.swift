/// Functions for finding characters in strings or checking characters.
///
/// 移植自 org.commonmark.text.Characters。Java 的 `int codePoint` 参数对应 Swift 的
/// `Character`(取第一个 Unicode scalar 判定,等价 Java 只看第一个 code point 的行为);
/// `CharSequence` 参数对应 `CharSequenceLike`(String/BlockContent)。
///
/// Swift 习惯化:序列方法已迁移为 `CharSequenceLike` 扩展(如 `s.isSpaceOrTab(at:)`);
/// 本类型的静态方法保留为 deprecated 转发。单字符判定方法(`isLetterCodePoint` 等)
/// 作用于 `Character` 而非序列,保留在本类型。
public enum Characters {

    @available(*, deprecated, renamed: "CharSequenceLike.firstIndex(of:from:)")
    public static func find<S: CharSequenceLike>(_ c: Character, _ s: S, _ startIndex: Int) -> Int {
        s.firstIndex(of: c, from: startIndex)
    }

    @available(*, deprecated, renamed: "CharSequenceLike.firstLineBreakIndex(from:)")
    public static func findLineBreak<S: CharSequenceLike>(_ s: S, _ startIndex: Int) -> Int {
        s.firstLineBreakIndex(from: startIndex)
    }

    /// See [blank line](https://spec.commonmark.org/0.31.2/#blank-line)
    @available(*, deprecated, renamed: "CharSequenceLike.isBlank")
    public static func isBlank<S: CharSequenceLike>(_ s: S) -> Bool {
        s.isBlank
    }

    @available(*, deprecated, renamed: "CharSequenceLike.hasNonSpace")
    public static func hasNonSpace<S: CharSequenceLike>(_ s: S) -> Bool {
        s.hasNonSpace
    }

    @available(*, deprecated, renamed: "CharSequenceLike.isLetter(at:)")
    public static func isLetter<S: CharSequenceLike>(_ s: S, _ index: Int) -> Bool {
        s.isLetter(at: index)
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

    @available(*, deprecated, renamed: "CharSequenceLike.isSpaceOrTab(at:)")
    public static func isSpaceOrTab<S: CharSequenceLike>(_ s: S, _ index: Int) -> Bool {
        s.isSpaceOrTab(at: index)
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

    @available(*, deprecated, renamed: "CharSequenceLike.skip(_:from:to:)")
    public static func skip<S: CharSequenceLike>(_ skip: Character, _ s: S, _ startIndex: Int, _ endIndex: Int) -> Int {
        s.skip(skip, from: startIndex, to: endIndex)
    }

    @available(*, deprecated, renamed: "CharSequenceLike.skipBackwards(_:from:to:)")
    public static func skipBackwards<S: CharSequenceLike>(_ skip: Character, _ s: S, _ startIndex: Int, _ lastIndex: Int) -> Int {
        s.skipBackwards(skip, from: startIndex, to: lastIndex)
    }

    @available(*, deprecated, renamed: "CharSequenceLike.skipSpaceTab(from:to:)")
    public static func skipSpaceTab<S: CharSequenceLike>(_ s: S, _ startIndex: Int, _ endIndex: Int) -> Int {
        s.skipSpaceTab(from: startIndex, to: endIndex)
    }

    @available(*, deprecated, renamed: "CharSequenceLike.skipSpaceTabBackwards(from:to:)")
    public static func skipSpaceTabBackwards<S: CharSequenceLike>(_ s: S, _ startIndex: Int, _ lastIndex: Int) -> Int {
        s.skipSpaceTabBackwards(from: startIndex, to: lastIndex)
    }
}

/// 序列级字符判定/查找(原 `Characters` 静态方法的 Swift 习惯形态)。
///
/// 索引均为 UTF-16 码元偏移;查找类方法未命中返回 -1(与 Java 一致)。
extension CharSequenceLike {

    /// 从 startIndex 起第一个等于 c 的 UTF-16 偏移;未命中返回 -1。
    public func firstIndex(of c: Character, from startIndex: Int) -> Int {
        let length = utf16Count
        precondition(
            startIndex >= 0 && startIndex <= length,
            "startIndex \(startIndex) out of range, length: \(length)")
        for i in startIndex..<length {
            if charAt(i) == c {
                return i
            }
        }
        return -1
    }

    /// 从 startIndex 起第一个 \n 或 \r 的 UTF-16 偏移;未命中返回 -1。
    public func firstLineBreakIndex(from startIndex: Int) -> Int {
        let length = utf16Count
        precondition(
            startIndex >= 0 && startIndex <= length,
            "startIndex \(startIndex) out of range, length: \(length)")
        for i in startIndex..<length {
            switch charAt(i) {
            case "\n", "\r":
                return i
            default:
                break
            }
        }
        return -1
    }

    /// See [blank line](https://spec.commonmark.org/0.31.2/#blank-line)
    public var isBlank: Bool {
        skipSpaceTab(from: 0, to: utf16Count) == utf16Count
    }

    /// 是否含非空格字符(Java `hasNonSpace`:只跳过空格,不含 tab)。
    public var hasNonSpace: Bool {
        skip(" ", from: 0, to: utf16Count) != utf16Count
    }

    public func isLetter(at index: Int) -> Bool {
        Characters.isLetterCodePoint(charAt(index))
    }

    public func isSpaceOrTab(at index: Int) -> Bool {
        if index < utf16Count {
            switch charAt(index) {
            case " ", "\t":
                return true
            default:
                break
            }
        }
        return false
    }

    /// 从 startIndex 起第一个不等于 skip 的偏移;全部相等返回 endIndex。
    public func skip(_ skip: Character, from startIndex: Int, to endIndex: Int) -> Int {
        // startIndex > endIndex 时 stdlib Range 会以无意义错误信息崩溃;此处显式契约
        // (Java 对应实现循环不执行、正常返回)。
        precondition(
            startIndex >= 0 && startIndex <= endIndex && endIndex <= utf16Count,
            "invalid range [\(startIndex), \(endIndex)), length: \(utf16Count)")
        for i in startIndex..<endIndex {
            if charAt(i) != skip {
                return i
            }
        }
        return endIndex
    }

    public func skipBackwards(_ skip: Character, from startIndex: Int, to lastIndex: Int) -> Int {
        if startIndex < lastIndex { return lastIndex - 1 }
        for i in stride(from: startIndex, through: lastIndex, by: -1) {
            if charAt(i) != skip {
                return i
            }
        }
        return lastIndex - 1
    }

    public func skipSpaceTab(from startIndex: Int, to endIndex: Int) -> Int {
        precondition(
            startIndex >= 0 && startIndex <= endIndex && endIndex <= utf16Count,
            "invalid range [\(startIndex), \(endIndex)), length: \(utf16Count)")
        for i in startIndex..<endIndex {
            switch charAt(i) {
            case " ", "\t":
                break
            default:
                return i
            }
        }
        return endIndex
    }

    public func skipSpaceTabBackwards(from startIndex: Int, to lastIndex: Int) -> Int {
        if startIndex < lastIndex { return lastIndex - 1 }
        for i in stride(from: startIndex, through: lastIndex, by: -1) {
            switch charAt(i) {
            case " ", "\t":
                break
            default:
                return i
            }
        }
        return lastIndex - 1
    }
}
