/// 移植自 org.commonmark.renderer.text.TextContentWriter
public final class TextContentWriter {

    /// 内部缓冲(对应 Java 的 Appendable 输出)
    final class Buffer {
        var value = ""
    }

    private let buffer: Buffer
    private let lineBreakRendering: LineBreakRendering

    private var prefixes: [String] = []
    private var tight: [Bool] = []

    private var blockSeparator: String? = nil
    private var lastChar: Character = "\0"

    init(_ buffer: Buffer) {
        self.buffer = buffer
        self.lineBreakRendering = .compact
    }

    init(_ buffer: Buffer, _ lineBreakRendering: LineBreakRendering) {
        self.buffer = buffer
        self.lineBreakRendering = lineBreakRendering
    }

    public func whitespace() {
        if lastChar != "\0" && lastChar != " " {
            write(" ")
        }
    }

    public func colon() {
        if lastChar != "\0" && lastChar != ":" {
            write(":")
        }
    }

    public func line() {
        append("\n")
        writePrefixes()
    }

    public func block() {
        blockSeparator =
            lineBreakRendering == .strip
            ? " "
            : lineBreakRendering == .compact || isTight() ? "\n" : "\n\n"
    }

    public func resetBlock() {
        blockSeparator = nil
    }

    public func writeStripped(_ s: String) {
        // Java: s.replaceAll("[\\r\\n\\s]+", " ")
        var result = ""
        var inWhitespace = false
        for c in s {
            if c == "\r" || c == "\n" || c == " " || c == "\t" || c == "\u{B}" || c == "\u{C}" {
                if !inWhitespace {
                    result.append(" ")
                    inWhitespace = true
                }
            } else {
                result.append(c)
                inWhitespace = false
            }
        }
        write(result)
    }

    public func write(_ s: String) {
        flushBlockSeparator()
        append(s)
    }

    public func write(_ c: Character) {
        flushBlockSeparator()
        append(c)
    }

    /// Push a prefix onto the top of the stack. All prefixes are written at the beginning of
    /// each line, until the prefix is popped again.
    public func pushPrefix(_ prefix: String) {
        prefixes.append(prefix)
    }

    /// Write a prefix.
    public func writePrefix(_ prefix: String) {
        write(prefix)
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

    private func isTight() -> Bool {
        !tight.isEmpty && tight.last!
    }

    private func writePrefixes() {
        for prefix in prefixes {
            append(prefix)
        }
    }

    /// If a block separator has been enqueued with `block()` but not yet written, write it now.
    private func flushBlockSeparator() {
        if let separator = blockSeparator {
            if separator == "\n" || separator == "\n\n" {
                for c in separator {
                    append(c)
                    writePrefixes()
                }
            } else {
                append(separator)
            }
            blockSeparator = nil
        }
    }

    private func append(_ s: String) {
        buffer.value.append(s)

        if !s.isEmpty {
            lastChar = lastCharOf(s)
        }
    }

    private func append(_ c: Character) {
        buffer.value.append(c)

        lastChar = c
    }

    /// Java 记录最后一个 UTF-16 码元;取码元级字符(比较目标均为 ASCII)
    private func lastCharOf(_ s: String) -> Character {
        if let lastUnit = s.utf16.last, let scalar = Unicode.Scalar(lastUnit) {
            return Character(scalar)
        }
        return s.last!
    }
}
