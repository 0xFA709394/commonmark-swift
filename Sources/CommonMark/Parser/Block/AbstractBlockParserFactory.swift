/// 移植自 org.commonmark.parser.block.AbstractBlockParserFactory
open class AbstractBlockParserFactory: BlockParserFactory {

    public init() {}

    open func tryStart(_ state: ParserState, _ matchedBlockParser: MatchedBlockParser) -> BlockStart? {
        // Java 抽象方法
        preconditionFailure("tryStart must be overridden by subclass")
    }
}
