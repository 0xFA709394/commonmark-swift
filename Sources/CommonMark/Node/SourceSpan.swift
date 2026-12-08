/// A source span references a snippet of text from the source input.
///
/// It has a starting position (line and column index) and a length of how many characters it spans.
///
/// For example, this CommonMark source text:
///
///     > foo
///
/// The `BlockQuote` node would have this source span: line 0, column 0, length 5.
///
/// The `Paragraph` node inside it would have: line 0, column 2, length 3.
///
/// If a block has multiple lines, it will have a source span for each line.
///
/// Note that the column index and length are measured in UTF-16 code units (like Java characters).
/// If you're outputting them to be consumed by another programming language, e.g. one that uses
/// UTF-8 strings, you will need to translate them, otherwise characters such as emojis will result
/// in incorrect positions.
///
/// 移植自 org.commonmark.node.SourceSpan
public struct SourceSpan: Equatable, Hashable {

    /// 0-based line index, e.g. 0 for first line, 1 for the second line, etc
    public let lineIndex: Int

    /// 0-based index of column (character on line) in source, e.g. 0 for the first character
    /// of a line, 1 for the second character, etc
    public let columnIndex: Int

    /// 0-based index in whole input
    public let inputIndex: Int

    /// length of the span in characters (UTF-16 code units)
    public let length: Int

    @available(*, deprecated, renamed: "SourceSpan.init(lineIndex:columnIndex:inputIndex:length:)")
    public static func of(_ line: Int, _ col: Int, _ input: Int, _ length: Int) -> SourceSpan {
        SourceSpan(lineIndex: line, columnIndex: col, inputIndex: input, length: length)
    }

    public init(lineIndex: Int, columnIndex: Int, inputIndex: Int, length: Int) {
        precondition(lineIndex >= 0, "lineIndex must be >= 0")
        precondition(columnIndex >= 0, "columnIndex must be >= 0")
        precondition(inputIndex >= 0, "inputIndex must be >= 0")
        precondition(length >= 0, "length must be >= 0")
        self.lineIndex = lineIndex
        self.columnIndex = columnIndex
        self.inputIndex = inputIndex
        self.length = length
    }

    public func subspan(from beginIndex: Int) -> SourceSpan {
        subspan(from: beginIndex, to: length)
    }

    public func subspan(from beginIndex: Int, to endIndex: Int) -> SourceSpan {
        precondition(beginIndex >= 0, "beginIndex must be >= 0")
        precondition(beginIndex <= length, "beginIndex must be <= length")
        precondition(endIndex >= 0, "endIndex must be >= 0")
        precondition(endIndex <= length, "endIndex must be <= length")
        precondition(beginIndex <= endIndex, "beginIndex must be <= endIndex")
        if beginIndex == 0 && endIndex == length {
            return self
        }
        return SourceSpan(
            lineIndex: lineIndex,
            columnIndex: columnIndex + beginIndex,
            inputIndex: inputIndex + beginIndex,
            length: endIndex - beginIndex)
    }

    @available(*, deprecated, renamed: "subspan(from:)")
    public func subSpan(_ beginIndex: Int) -> SourceSpan {
        subspan(from: beginIndex)
    }

    @available(*, deprecated, renamed: "subspan(from:to:)")
    public func subSpan(_ beginIndex: Int, _ endIndex: Int) -> SourceSpan {
        subspan(from: beginIndex, to: endIndex)
    }
}

extension SourceSpan: CustomStringConvertible {
    public var description: String {
        "SourceSpan{line=\(lineIndex), column=\(columnIndex), input=\(inputIndex), length=\(length)}"
    }
}
