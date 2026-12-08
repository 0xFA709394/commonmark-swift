/// A set of lines (`SourceLine`) from the input source.
///
/// 移植自 org.commonmark.parser.SourceLines(引用语义,与 Java class 一致)
public final class SourceLines {

    private var storage: [SourceLine] = []

    public init() {}

    public init(_ sourceLine: SourceLine) {
        storage.append(sourceLine)
    }

    public init(_ sourceLines: [SourceLine]) {
        storage = sourceLines
    }

    @available(*, deprecated, renamed: "SourceLines.init()")
    public static func empty() -> SourceLines {
        SourceLines()
    }

    @available(*, deprecated, renamed: "SourceLines.init(_:)")
    public static func of(_ sourceLine: SourceLine) -> SourceLines {
        SourceLines(sourceLine)
    }

    @available(*, deprecated, renamed: "SourceLines.init(_:)")
    public static func of(_ sourceLines: [SourceLine]) -> SourceLines {
        SourceLines(sourceLines)
    }

    public func append(_ sourceLine: SourceLine) {
        storage.append(sourceLine)
    }

    @available(*, deprecated, renamed: "append(_:)")
    public func addLine(_ sourceLine: SourceLine) {
        append(sourceLine)
    }

    /// 全部行(按顺序)。
    public var lines: [SourceLine] {
        storage
    }

    public var isEmpty: Bool {
        storage.isEmpty
    }

    /// 拼接全部行内容(以 \n 连接)。
    public var content: String {
        storage.map(\.content).joined(separator: "\n")
    }

    /// 全部非 nil 的 source span(按行序)。
    public var sourceSpans: [SourceSpan] {
        storage.compactMap(\.sourceSpan)
    }

    @available(*, deprecated, renamed: "lines")
    public func getLines() -> [SourceLine] {
        storage
    }

    @available(*, deprecated, renamed: "content")
    public func getContent() -> String {
        content
    }

    @available(*, deprecated, renamed: "sourceSpans")
    public func getSourceSpans() -> [SourceSpan] {
        sourceSpans
    }
}
