/// 移植自 org.commonmark.parser.beta.Scanner
///
/// 索引为 UTF-16 码元偏移;`peek()`/`peekCodePoint()` 返回 `Character`。
/// 偏差说明:Java `peek()` 返回 UTF-16 码元(char),对代理区字符返回孤立代理;
/// Swift `Character` 无法表示孤立代理,统一返回完整标量字符——对所有解析判定
/// (与 ASCII 比较)行为一致。
///
/// 性能说明:每行缓存 `[UInt16]` 码元数组(setLine 时一次性拷贝),字符访问 O(1)。
public final class Scanner {

    /// Character representing the end of input source (or outside of the text in case of the
    /// "previous" methods).
    ///
    /// Note that we can use NULL to represent this because CommonMark does not allow those in the
    /// input (we replace them in the beginning of parsing).
    public static let end: Character = "\0"

    @available(*, deprecated, renamed: "end")
    public static let END: Character = end

    // Lines without newlines at the end. The scanner will yield `\n` between lines because they're
    // significant for parsing and the final output. There is no `\n` after the last line.
    private let lines: [SourceLine]
    // Which line we're at.
    private var lineIndex: Int
    // The index within the line. If index == length, we pretend that there's a `\n` and only
    // advance after we yield that.
    private var index: Int

    // Current line or "" if at the end of the lines (using "" instead of nil saves a nil check)
    private var line = SourceLine(content: "", span: nil)
    private var lineUtf16: [UInt16] = []
    private var lineLength = 0
    // lineUtf16 缓存对应的行号;-1 表示尚未缓存(同一行的 setLine 不重复拷贝,避免 O(n²))
    private var cachedLineIndex = -1

    init(_ lines: [SourceLine], _ lineIndex: Int, _ index: Int) {
        self.lines = lines
        self.lineIndex = lineIndex
        self.index = index
        if !lines.isEmpty {
            Scanner.checkPosition(lines, lineIndex, index)
            setLine(lineIndex)
        }
    }

    public convenience init(lines: SourceLines) {
        self.init(lines.lines, 0, 0)
    }

    @available(*, deprecated, renamed: "Scanner.init(lines:)")
    public static func of(_ lines: SourceLines) -> Scanner {
        Scanner(lines: lines)
    }

    public func peek() -> Character {
        if index < lineLength {
            return charAtIndex(index)
        } else {
            if lineIndex < lines.count - 1 {
                return "\n"
            } else {
                // Don't return newline for end of last line
                return Scanner.end
            }
        }
    }

    public func peekCodePoint() -> Character {
        if index < lineLength {
            // charAtIndex 返回完整标量(代理对已拼合),等价 Java 的 codePoint 语义
            return charAtIndex(index)
        } else {
            if lineIndex < lines.count - 1 {
                return "\n"
            } else {
                return Scanner.end
            }
        }
    }

    public func peekPreviousCodePoint() -> Character {
        if index > 0 {
            // 偏移 index-1 落在代理对后半时,charAtIndex 返回完整标量,等价 Java 的拼合逻辑
            return charAtIndex(index - 1)
        } else {
            if lineIndex > 0 {
                return "\n"
            } else {
                return Scanner.end
            }
        }
    }

    public func hasNext() -> Bool {
        if index < lineLength {
            return true
        } else {
            // No newline at end of last line
            return lineIndex < lines.count - 1
        }
    }

    public func next() {
        index += 1
        if index > lineLength {
            lineIndex += 1
            setLine(lineIndex)
            index = 0
        }
    }

    /// Check if the specified char is next and advance the position.
    ///
    /// - Parameter c: the char to check (including newline characters)
    /// - Returns: true if matched and position was advanced, false otherwise
    @discardableResult
    public func next(_ c: Character) -> Bool {
        if peek() == c {
            next()
            return true
        } else {
            return false
        }
    }

    /// Check if we have the specified content on the line and advance the position. Note that if
    /// you want to match newline characters, use `next(_ c: Character)`.
    ///
    /// - Parameter content: the text content to match on a single line (excluding newlines)
    /// - Returns: true if matched and position was advanced, false otherwise
    @discardableResult
    public func next(_ content: String) -> Bool {
        let count = content.utf16Count
        if index < lineLength && index + count <= lineLength {
            // 按 UTF-16 码元逐个比较(等价 Java 的 charAt 循环)
            for (i, unit) in content.utf16.enumerated() {
                if lineUtf16[index + i] != unit {
                    return false
                }
            }
            index += count
            return true
        } else {
            return false
        }
    }

    @discardableResult
    public func matchMultiple(_ c: Character) -> Int {
        var count = 0
        while peek() == c {
            count += 1
            next()
        }
        return count
    }

    @discardableResult
    public func match(_ matcher: some CharMatcher) -> Int {
        var count = 0
        while matcher.matches(peek()) {
            count += 1
            next()
        }
        return count
    }

    @discardableResult
    public func whitespace() -> Int {
        var count = 0
        while true {
            switch peek() {
            case " ", "\t", "\n", "\u{B}", "\u{C}", "\r":
                count += 1
                next()
            default:
                return count
            }
        }
    }

    public func find(_ c: Character) -> Int {
        var count = 0
        while true {
            let cur = peek()
            if cur == Scanner.end {
                return -1
            } else if cur == c {
                return count
            }
            count += 1
            next()
        }
    }

    public func find(_ matcher: some CharMatcher) -> Int {
        var count = 0
        while true {
            let c = peek()
            if c == Scanner.end {
                return -1
            } else if matcher.matches(c) {
                return count
            }
            count += 1
            next()
        }
    }

    // Don't expose the int index, because it would be good if we could switch input to a
    // List<String> of lines later instead of one contiguous String.
    public var currentPosition: Position {
        get {
            Position(lineIndex: lineIndex, index: index)
        }
        set {
            Scanner.checkPosition(lines, newValue.lineIndex, newValue.index)
            lineIndex = newValue.lineIndex
            index = newValue.index
            setLine(lineIndex)
        }
    }

    @available(*, deprecated, renamed: "currentPosition")
    public func position() -> Position {
        currentPosition
    }

    @available(*, deprecated, renamed: "currentPosition")
    public func setPosition(_ position: Position) {
        currentPosition = position
    }

    // For cases where the caller appends the result to a String, we could offer another
    // method to avoid some unnecessary copying.
    public func source(from begin: Position, to end: Position) -> SourceLines {
        if begin.lineIndex == end.lineIndex {
            // Shortcut for common case of text from a single line
            let line = lines[begin.lineIndex]
            let newContent = line.content.utf16Substring(from: begin.index, to: end.index)
            var newSourceSpan: SourceSpan? = nil
            if let sourceSpan = line.sourceSpan {
                newSourceSpan = sourceSpan.subspan(from: begin.index, to: end.index)
            }
            return SourceLines(SourceLine(content: newContent, span: newSourceSpan))
        } else {
            let sourceLines = SourceLines()

            let firstLine = lines[begin.lineIndex]
            sourceLines.append(firstLine.substring(from: begin.index, to: firstLine.content.utf16Count))

            // Lines between begin and end (we are appending the full line)
            for line in (begin.lineIndex + 1)..<end.lineIndex {
                sourceLines.append(lines[line])
            }

            let lastLine = lines[end.lineIndex]
            sourceLines.append(lastLine.substring(from: 0, to: end.index))
            return sourceLines
        }
    }

    @available(*, deprecated, renamed: "source(from:to:)")
    public func getSource(_ begin: Position, _ end: Position) -> SourceLines {
        source(from: begin, to: end)
    }

    private func setLine(_ lineIndex: Int) {
        let newLine = lineIndex < lines.count ? lines[lineIndex] : SourceLine(content: "", span: nil)
        line = newLine
        lineLength = newLine.content.utf16Count
        if lineIndex != cachedLineIndex {
            lineUtf16 = Array(newLine.content.utf16)
            cachedLineIndex = lineIndex
        }
    }

    /// 返回 UTF-16 码元偏移处的完整标量字符(代理对拼合),O(1)。
    private func charAtIndex(_ i: Int) -> Character {
        let unit = lineUtf16[i]
        if unit < 0xD800 || unit > 0xDFFF {
            // BMP 非代理区:直接成标量
            return Character(Unicode.Scalar(unit)!)
        } else if unit < 0xDC00 {
            // 高代理(lead):尝试与下一码元拼合
            if i + 1 < lineLength {
                let trail = lineUtf16[i + 1]
                if trail >= 0xDC00 && trail <= 0xDFFF {
                    return Character(String(decoding: [unit, trail], as: UTF16.self))
                }
            }
            // 孤立高代理(Java 返回孤立 char;此处用 U+FFFD,比较行为一致)
            return "\u{FFFD}"
        } else {
            // 低代理(trail):与前一码元拼合
            if i > 0 {
                let lead = lineUtf16[i - 1]
                if lead >= 0xD800 && lead < 0xDC00 {
                    return Character(String(decoding: [lead, unit], as: UTF16.self))
                }
            }
            return "\u{FFFD}"
        }
    }

    private static func checkPosition(_ lines: [SourceLine], _ lineIndex: Int, _ index: Int) {
        // Java: IllegalArgumentException
        precondition(
            lineIndex >= 0 && lineIndex < lines.count,
            "Line index \(lineIndex) out of range, number of lines: \(lines.count)")
        let line = lines[lineIndex]
        precondition(
            index >= 0 && index <= line.content.utf16Count,
            "Index \(index) out of range, line length: \(line.content.utf16Count)")
    }
}
