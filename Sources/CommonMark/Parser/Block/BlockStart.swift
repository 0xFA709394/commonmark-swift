/// Result object for starting parsing of a block, see static methods for constructors.
///
/// 移植自 org.commonmark.parser.block.BlockStart 与 org.commonmark.internal.BlockStartImpl
/// (Java 的 public 抽象类 + internal 实现类合并为一个 final class;nil 表示 none)。
public final class BlockStart {

    let blockParsers: [any BlockParser]
    var newIndex = -1
    var newColumn = -1
    var replaceActiveBlockParser = false
    var replaceParagraphLines = 0

    private init(_ blockParsers: [any BlockParser]) {
        self.blockParsers = blockParsers
    }

    /// Result for when there is no block start.
    public static func none() -> BlockStart? {
        nil
    }

    /// Start block(s) with the specified parser(s).
    public static func of(_ blockParsers: any BlockParser...) -> BlockStart {
        BlockStart(blockParsers)
    }

    /// Continue parsing at the specified index.
    ///
    /// - Parameter newIndex: the new index, see `ParserState.index`
    @discardableResult
    public func atIndex(_ newIndex: Int) -> BlockStart {
        self.newIndex = newIndex
        return self
    }

    /// Continue parsing at the specified column (for tab handling).
    ///
    /// - Parameter newColumn: the new column, see `ParserState.column`
    @discardableResult
    public func atColumn(_ newColumn: Int) -> BlockStart {
        self.newColumn = newColumn
        return self
    }

    @available(*, deprecated, message: "use replaceParagraphLines(_:) instead")
    @discardableResult
    public func replacingActiveBlockParser() -> BlockStart {
        replaceActiveBlockParser = true
        return self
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
    @discardableResult
    public func replaceParagraphLines(_ lines: Int) -> BlockStart {
        precondition(lines >= 1, "Lines must be >= 1")
        replaceParagraphLines = lines
        return self
    }
}
