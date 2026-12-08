/// Parser for a specific block node.
///
/// Implementations should subclass `AbstractBlockParser` instead of implementing this directly.
///
/// 移植自 org.commonmark.parser.block.BlockParser
public protocol BlockParser {
    /// Return true if the block that is parsed is a container (contains other blocks), or false
    /// if it's a leaf.
    var isContainer: Bool { get }

    /// Return true if the block can have lazy continuation lines.
    ///
    /// Lazy continuation lines are lines that were rejected by `tryContinue(_:)` but didn't
    /// match any other block parsers either.
    ///
    /// If true is returned here, those lines will get added via `addLine(_:)`. For false, the
    /// block is closed instead.
    var canHaveLazyContinuationLines: Bool { get }

    func canContain(_ childBlock: Block) -> Bool

    var block: Block { get }

    @available(*, deprecated, renamed: "continueParsing(_:)")
    func tryContinue(_ parserState: ParserState) -> BlockContinue?

    func continueParsing(_ parserState: ParserState) -> BlockContinue?

    /// Append the part of a line that belongs to this block parser to parse (i.e. without any
    /// container block markers). Note that the line will only include a source span if source
    /// spans are enabled for inlines.
    func appendLine(_ line: SourceLine)

    @available(*, deprecated, renamed: "appendLine(_:)")
    func addLine(_ line: SourceLine)

    /// Append a source span of the currently parsed block. The default implementation in
    /// `AbstractBlockParser` appends it to the block.
    func appendSourceSpan(_ sourceSpan: SourceSpan)

    @available(*, deprecated, renamed: "appendSourceSpan(_:)")
    func addSourceSpan(_ sourceSpan: SourceSpan)

    /// Definitions parsed by this parser, available during inline parsing through
    /// `InlineParserContext.definition(of:for:)`.
    var definitions: [any AnyDefinitionMap] { get }

    @available(*, deprecated, renamed: "definitions")
    func getDefinitions() -> [any AnyDefinitionMap]

    func closeBlock()

    func parseInlines(_ inlineParser: InlineParser)
}

extension BlockParser {
    public func appendLine(_ line: SourceLine) {
        addLine(line)
    }

    @available(*, deprecated, renamed: "appendLine(_:)")
    public func addLine(_ line: SourceLine) {
        appendLine(line)
    }

    public func appendSourceSpan(_ sourceSpan: SourceSpan) {
        addSourceSpan(sourceSpan)
    }

    @available(*, deprecated, renamed: "appendSourceSpan(_:)")
    public func addSourceSpan(_ sourceSpan: SourceSpan) {
        appendSourceSpan(sourceSpan)
    }

    public var definitions: [any AnyDefinitionMap] {
        getDefinitions()
    }

    @available(*, deprecated, renamed: "definitions")
    public func getDefinitions() -> [any AnyDefinitionMap] {
        definitions
    }
}
