/// 移植自 org.commonmark.parser.block.AbstractBlockParserFactory
open class AbstractBlockParserFactory: BlockParserFactory {

    public init() {}

    // 旧 override 点;默认实现保持"必须覆盖"语义
    @available(*, deprecated, renamed: "start(_:matched:)")
    open func tryStart(_ state: ParserState, _ matchedBlockParser: MatchedBlockParser) -> BlockStart? {
        // Java 抽象方法
        preconditionFailure("tryStart must be overridden by subclass")
    }

    // 新 override 点;默认转发到旧方法以兼容未迁移的子类。
    // 此调用是兼容层 trampoline,会产生 1 处预期 deprecation warning。
    open func start(_ state: ParserState, matched matchedBlockParser: MatchedBlockParser) -> BlockStart? {
        tryStart(state, matchedBlockParser)
    }
}
