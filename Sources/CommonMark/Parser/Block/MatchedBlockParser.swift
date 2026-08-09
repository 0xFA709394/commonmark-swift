/// Open block parser that was last matched during the continue phase. This is different from the
/// currently active block parser, as an unmatched block is only closed when a new block is started.
///
/// 移植自 org.commonmark.parser.block.MatchedBlockParser。
/// 本协议不应由客户端实现。
public protocol MatchedBlockParser {
    var matchedBlockParser: any BlockParser { get }

    /// Returns the current paragraph lines if the matched block is a paragraph. If you want to
    /// use some or all of the lines for starting a new block instead, use
    /// `BlockStart.replaceParagraphLines(_:)`.
    ///
    /// - Returns: paragraph content or an empty list
    var paragraphLines: SourceLines { get }
}
