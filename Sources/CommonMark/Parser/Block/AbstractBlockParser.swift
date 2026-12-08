/// 移植自 org.commonmark.parser.block.AbstractBlockParser
open class AbstractBlockParser: BlockParser {

    public init() {}

    open var isContainer: Bool { false }

    open var canHaveLazyContinuationLines: Bool { false }

    open func canContain(_ childBlock: Block) -> Bool { false }

    open var block: Block {
        // Java 抽象方法
        preconditionFailure("block must be overridden by subclass")
    }

    // 旧 override 点;默认实现保持"必须覆盖"语义
    @available(*, deprecated, renamed: "continueParsing(_:)")
    open func tryContinue(_ parserState: ParserState) -> BlockContinue? {
        preconditionFailure("tryContinue must be overridden by subclass")
    }

    // 新 override 点;默认转发到旧方法以兼容未迁移的子类。
    // 此调用是兼容层 trampoline,会产生 1 处预期 deprecation warning。
    open func continueParsing(_ parserState: ParserState) -> BlockContinue? {
        tryContinue(parserState)
    }

    open func appendLine(_ line: SourceLine) {
        addLine(line)
    }

    @available(*, deprecated, renamed: "appendLine(_:)")
    open func addLine(_ line: SourceLine) {}

    open func appendSourceSpan(_ sourceSpan: SourceSpan) {
        addSourceSpan(sourceSpan)
    }

    @available(*, deprecated, renamed: "appendSourceSpan(_:)")
    open func addSourceSpan(_ sourceSpan: SourceSpan) {
        block.appendSourceSpan(sourceSpan)
    }

    open var definitions: [any AnyDefinitionMap] { getDefinitions() }

    @available(*, deprecated, renamed: "definitions")
    open func getDefinitions() -> [any AnyDefinitionMap] { [] }

    open func closeBlock() {}

    open func parseInlines(_ inlineParser: InlineParser) {}
}
