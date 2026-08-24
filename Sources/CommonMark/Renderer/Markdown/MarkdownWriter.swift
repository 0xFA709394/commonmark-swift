/// Writer for Markdown (CommonMark) text.
///
/// 移植自 org.commonmark.renderer.markdown.MarkdownWriter
public final class MarkdownWriter {

    /// 内部缓冲(对应 Java 的 Appendable 输出)
    final class Buffer {
        var value = ""
    }

    private let buffer: Buffer
    private let lineSeparator: String

    private var blockSeparator = 0
    private var lastChar: Character = "\0"
    private var atLineStart = true

    // Stacks of settings that affect various rendering behaviors. The common pattern here is that
    // callers use "push" to change a setting, render some nodes, and then "pop" the setting off
    // the stack again to restore previous state.
    private var prefixes: [String] = []
    private var tight: [Bool] = []
    private var rawEscapes: [any CharMatcher] = []

    init(_ buffer: Buffer) {
        self.buffer = buffer
        self.lineSeparator = "\n"
    }

    init(_ buffer: Buffer, _ lineSeparator: String) {
        self.buffer = buffer
        self.lineSeparator = lineSeparator
    }

    /// Write the supplied string (raw/unescaped except if `pushRawEscape` was used).
    public func raw(_ s: String) {
        flushBlockSeparator()
        write(s, nil)
    }

    /// Write the supplied character (raw/unescaped except if `pushRawEscape` was used).
    public func raw(_ c: Character) {
        flushBlockSeparator()
        write(c)
    }

    /// Write the supplied string with escaping.
    ///
    /// - Parameters:
    ///   - s: the string to write
    ///   - escape: which characters to escape
    public func text(_ s: String, _ escape: (any CharMatcher)?) {
        if s.isEmpty {
            return
        }
        flushBlockSeparator()
        write(s, escape)

        lastChar = lastCharOf(s)
        atLineStart = false
    }

    /// Write a line separator (line terminator).
    public func line() {
        write(lineSeparator)
        writePrefixes()
        atLineStart = true
    }

    /// Enqueue a block separator to be written before the next text is written. Block separators
    /// are not written straight away because if there are no more blocks to write we don't want a
    /// separator (at the end of the document).
    public func block() {
        // Remember whether this should be a tight or loose separator now because tight could get
        // changed in between this and the next flush.
        blockSeparator = isTight() ? 1 : 2
        atLineStart = true
    }

    /// Push a prefix onto the top of the stack. All prefixes are written at the beginning of
    /// each line, until the prefix is popped again.
    public func pushPrefix(_ prefix: String) {
        prefixes.append(prefix)
    }

    /// Write a prefix.
    public func writePrefix(_ prefix: String) {
        let tmp = atLineStart
        raw(prefix)
        atLineStart = tmp
    }

    /// Remove the last prefix from the top of the stack.
    public func popPrefix() {
        prefixes.removeLast()
    }

    /// Change whether blocks are tight or loose. Loose is the default where blocks are separated
    /// by a blank line. Tight is where blocks are not separated by a blank line. Tight blocks are
    /// used in lists, if there are no blank lines within the list.
    ///
    /// Note that changing this does not affect block separators that have already been enqueued
    /// with `block()`, only future ones.
    public func pushTight(_ tight: Bool) {
        self.tight.append(tight)
    }

    /// Remove the last "tight" setting from the top of the stack.
    public func popTight() {
        tight.removeLast()
    }

    /// Escape the characters matching the supplied matcher, in all text (text and raw). This
    /// might be useful to extensions that add another layer of syntax, e.g. the tables extension
    /// that uses `|` to separate cells and needs all `|` characters to be escaped (even in code
    /// spans).
    public func pushRawEscape(_ rawEscape: any CharMatcher) {
        rawEscapes.append(rawEscape)
    }

    /// Remove the last raw escape from the top of the stack.
    public func popRawEscape() {
        rawEscapes.removeLast()
    }

    /// the last character that was written
    public var lastWrittenChar: Character {
        lastChar
    }

    /// whether we're at the line start (not counting any prefixes), i.e. after a `line` or
    /// `block`.
    public var isAtLineStart: Bool {
        atLineStart
    }

    private func write(_ s: String, _ escape: (any CharMatcher)?) {
        if rawEscapes.isEmpty && escape == nil {
            // Normal fast path
            buffer.value.append(s)
        } else {
            // 按 Unicode 标量遍历(而非逐 UTF-16 码元 charAt):charAt 对代理对后半偏移
            // 返回完整标量,逐码元 append 会把非 BMP 字符(emoji 等)输出两次。
            // 转义目标均为 ASCII,标量级遍历与 Java 的码元级比较语义一致。
            for scalar in s.unicodeScalars {
                appendChar(Character(scalar), escape)
            }
        }

        if !s.isEmpty {
            lastChar = lastCharOf(s)
        }
        atLineStart = false
    }

    private func write(_ s: String) {
        buffer.value.append(s)

        lastChar = lastCharOf(s)
        atLineStart = false
    }

    private func write(_ c: Character) {
        appendChar(c, nil)

        lastChar = c
        atLineStart = false
    }

    private func writePrefixes() {
        if !prefixes.isEmpty {
            for prefix in prefixes {
                write(prefix, nil)
            }
        }
    }

    /// If a block separator has been enqueued with `block()` but not yet written, write it now.
    private func flushBlockSeparator() {
        if blockSeparator != 0 {
            write(lineSeparator)
            writePrefixes()
            if blockSeparator > 1 {
                write(lineSeparator)
                writePrefixes()
            }
            blockSeparator = 0
        }
    }

    private func appendChar(_ c: Character, _ escape: (any CharMatcher)?) {
        if needsEscaping(c, escape) {
            if c == "\n" {
                // Can't escape this with \, use numeric character reference
                buffer.value.append("&#10;")
            } else {
                buffer.value.append("\\")
                buffer.value.append(c)
            }
        } else {
            buffer.value.append(c)
        }
    }

    private func isTight() -> Bool {
        !tight.isEmpty && tight.last!
    }

    private func needsEscaping(_ c: Character, _ escape: (any CharMatcher)?) -> Bool {
        (escape != nil && escape!.matches(c)) || rawNeedsEscaping(c)
    }

    private func rawNeedsEscaping(_ c: Character) -> Bool {
        for rawEscape in rawEscapes {
            if rawEscape.matches(c) {
                return true
            }
        }
        return false
    }

    /// Java 记录最后一个 UTF-16 码元;取码元级字符(比较目标均为 ASCII)
    private func lastCharOf(_ s: String) -> Character {
        if let lastUnit = s.utf16.last, let scalar = Unicode.Scalar(lastUnit) {
            return Character(scalar)
        }
        return s.last!
    }
}
