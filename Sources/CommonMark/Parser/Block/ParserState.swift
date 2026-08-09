/// State of the parser that is used in block parsers.
///
/// 移植自 org.commonmark.parser.block.ParserState。
/// 本协议不应由客户端实现。
public protocol ParserState {
    /// the current source line being parsed (full line)
    var line: SourceLine { get }

    /// the current index within the line (0-based)
    var index: Int { get }

    /// the index of the next non-space character starting from `index` (may be the same)(0-based)
    var nextNonSpaceIndex: Int { get }

    /// The column is the position within the line after tab characters have been processed as
    /// 4-space tab stops. If the line doesn't contain any tabs, it's the same as the `index`.
    /// If the line starts with a tab, followed by text, then the column for the first character
    /// of the text is 4 (the index is 1).
    ///
    /// - Returns: the current column within the line (0-based)
    var column: Int { get }

    /// the indentation in columns (either by spaces or tab stop of 4), starting from `column`
    var indent: Int { get }

    /// true if the current line is blank starting from the index
    var isBlank: Bool { get }

    /// the deepest open block parser
    var activeBlockParser: any BlockParser { get }
}
