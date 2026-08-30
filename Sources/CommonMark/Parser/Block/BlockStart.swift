/// 块解析开始的结果;nil 表示不匹配(原 `BlockStart.none()`)。
/// 值类型:链式修饰返回修改后的副本。
///
/// 移植自 org.commonmark.parser.block.BlockStart 与 org.commonmark.internal.BlockStartImpl
/// (Java 的 public 抽象类 + internal 实现类合并为一个 struct;nil 表示 none)。
public struct BlockStart {

    public var blockParsers: [any BlockParser]
    public var newIndex = -1
    public var newColumn = -1
    public var replaceActiveBlockParser = false
    public var replaceParagraphLines = 0

    public init(_ blockParsers: any BlockParser...) {
        self.blockParsers = blockParsers
    }

    public init(_ blockParsers: [any BlockParser]) {
        self.blockParsers = blockParsers
    }

    /// Continue parsing at the specified index.
    ///
    /// - Parameter newIndex: the new index, see `ParserState.index`
    public func atIndex(_ newIndex: Int) -> BlockStart {
        var copy = self; copy.newIndex = newIndex; return copy
    }

    /// Continue parsing at the specified column (for tab handling).
    ///
    /// - Parameter newColumn: the new column, see `ParserState.column`
    public func atColumn(_ newColumn: Int) -> BlockStart {
        var copy = self; copy.newColumn = newColumn; return copy
    }

    /// Replace a number of lines from the current paragraph (as returned by
    /// `MatchedBlockParser.paragraphLines`) with the new block.
    ///
    /// This is useful for parsing blocks that start with normal paragraphs and only have special
    /// marker syntax in later lines, e.g. setext headings.
    ///
    /// Note that source spans from the replaced lines are automatically added to the new block.
    ///
    /// - Parameter lines: the number of lines to replace (at least 1); use `Int.max` to
    ///   replace the whole paragraph
    public func replaceParagraphLines(_ lines: Int) -> BlockStart {
        precondition(lines >= 1, "Lines must be >= 1")
        var copy = self; copy.replaceParagraphLines = lines; return copy
    }

    /// Replace the active block parser with the new block(s), e.g. an alert replacing
    /// the empty block quote it was promoted from.
    public func replacingActiveBlockParser() -> BlockStart {
        var copy = self; copy.replaceActiveBlockParser = true; return copy
    }
}

@available(*, deprecated, message: "用 BlockStart(...) 初始化器;不匹配时返回 nil")
extension BlockStart {
    public static func none() -> BlockStart? { nil }
    public static func of(_ blockParsers: any BlockParser...) -> BlockStart { BlockStart(blockParsers) }
}
