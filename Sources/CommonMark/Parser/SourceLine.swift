/// A line or part of a line from the input source.
///
/// 移植自 org.commonmark.parser.SourceLine。索引为 UTF-16 码元偏移。
public struct SourceLine {

    public let content: String
    public let sourceSpan: SourceSpan?

    public static func of(_ content: String, _ sourceSpan: SourceSpan?) -> SourceLine {
        SourceLine(content: content, sourceSpan: sourceSpan)
    }

    /// begin/end 为 UTF-16 码元偏移(与 Java substring 语义一致)
    public func substring(_ beginIndex: Int, _ endIndex: Int) -> SourceLine {
        let newContent = content.utf16Substring(from: beginIndex, to: endIndex)
        var newSourceSpan: SourceSpan? = nil
        if let span = sourceSpan {
            let length = endIndex - beginIndex
            if length != 0 {
                let columnIndex = span.columnIndex + beginIndex
                let inputIndex = span.inputIndex + beginIndex
                newSourceSpan = SourceSpan.of(span.lineIndex, columnIndex, inputIndex, length)
            }
        }
        return SourceLine.of(newContent, newSourceSpan)
    }
}
