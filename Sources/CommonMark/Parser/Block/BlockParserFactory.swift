/// Parser factory for a block node for determining when a block starts.
///
/// Implementations should subclass `AbstractBlockParserFactory` instead of implementing this
/// directly.
///
/// 移植自 org.commonmark.parser.block.BlockParserFactory
public protocol BlockParserFactory {
    @available(*, deprecated, renamed: "start(_:matched:)")
    func tryStart(_ state: ParserState, _ matchedBlockParser: MatchedBlockParser) -> BlockStart?

    func start(_ state: ParserState, matched matchedBlockParser: MatchedBlockParser) -> BlockStart?
}

extension BlockParserFactory {
    /// 旧需求的默认实现:转发到新方法,使只实现 `start(_:matched:)` 的直接实现者仍满足协议。
    @available(*, deprecated, renamed: "start(_:matched:)")
    public func tryStart(_ state: ParserState, _ matchedBlockParser: MatchedBlockParser) -> BlockStart? {
        start(state, matched: matchedBlockParser)
    }
}
