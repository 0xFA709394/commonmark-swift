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

    open func tryContinue(_ parserState: ParserState) -> BlockContinue? {
        preconditionFailure("tryContinue must be overridden by subclass")
    }

    open func addLine(_ line: SourceLine) {}

    open func addSourceSpan(_ sourceSpan: SourceSpan) {
        block.addSourceSpan(sourceSpan)
    }

    open func getDefinitions() -> [any AnyDefinitionMap] { [] }

    open func closeBlock() {}

    open func parseInlines(_ inlineParser: InlineParser) {}
}
