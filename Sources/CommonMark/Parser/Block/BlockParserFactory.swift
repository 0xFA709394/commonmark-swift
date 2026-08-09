/// Parser factory for a block node for determining when a block starts.
///
/// Implementations should subclass `AbstractBlockParserFactory` instead of implementing this
/// directly.
///
/// 移植自 org.commonmark.parser.block.BlockParserFactory
public protocol BlockParserFactory {
    func tryStart(_ state: ParserState, _ matchedBlockParser: MatchedBlockParser) -> BlockStart?
}
