/// A set of lines (`SourceLine`) from the input source.
///
/// 移植自 org.commonmark.parser.SourceLines(引用语义,与 Java class 一致)
public final class SourceLines {

    private var lines: [SourceLine] = []

    public static func empty() -> SourceLines {
        SourceLines()
    }

    public static func of(_ sourceLine: SourceLine) -> SourceLines {
        let sourceLines = SourceLines()
        sourceLines.addLine(sourceLine)
        return sourceLines
    }

    public static func of(_ sourceLines: [SourceLine]) -> SourceLines {
        let result = SourceLines()
        result.lines.append(contentsOf: sourceLines)
        return result
    }

    private init() {}

    public func addLine(_ sourceLine: SourceLine) {
        lines.append(sourceLine)
    }

    public func getLines() -> [SourceLine] {
        lines
    }

    public var isEmpty: Bool {
        lines.isEmpty
    }

    public func getContent() -> String {
        lines.map(\.content).joined(separator: "\n")
    }

    public func getSourceSpans() -> [SourceSpan] {
        lines.compactMap(\.sourceSpan)
    }
}
