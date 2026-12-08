/// A line or part of a line from the input source.
///
/// 移植自 org.commonmark.parser.SourceLine。索引为 UTF-16 码元偏移。
public struct SourceLine {

    public let content: String
    public let sourceSpan: SourceSpan?

    public init(content: String, span: SourceSpan?) {
        self.content = content
        self.sourceSpan = span
    }

    @available(*, deprecated, renamed: "SourceLine.init(content:span:)")
    public static func of(_ content: String, _ sourceSpan: SourceSpan?) -> SourceLine {
        SourceLine(content: content, span: sourceSpan)
    }

    /// begin/end 为 UTF-16 码元偏移(与 Java substring 语义一致)
    public func substring(from beginIndex: Int, to endIndex: Int) -> SourceLine {
        let newContent = content.utf16Substring(from: beginIndex, to: endIndex)
        var newSourceSpan: SourceSpan? = nil
        if let span = sourceSpan {
            let length = endIndex - beginIndex
            if length != 0 {
                let columnIndex = span.columnIndex + beginIndex
                let inputIndex = span.inputIndex + beginIndex
                newSourceSpan = SourceSpan(
                    lineIndex: span.lineIndex, columnIndex: columnIndex,
                    inputIndex: inputIndex, length: length)
            }
        }
        return SourceLine(content: newContent, span: newSourceSpan)
    }

    @available(*, deprecated, renamed: "substring(from:to:)")
    public func substring(_ beginIndex: Int, _ endIndex: Int) -> SourceLine {
        substring(from: beginIndex, to: endIndex)
    }
}
