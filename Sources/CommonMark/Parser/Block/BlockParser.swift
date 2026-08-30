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

    /// Add the part of a line that belongs to this block parser to parse (i.e. without any
    /// container block markers). Note that the line will only include a source span if source
    /// spans are enabled for inlines.
    func addLine(_ line: SourceLine)

    /// Add a source span of the currently parsed block. The default implementation in
    /// `AbstractBlockParser` adds it to the block.
    func addSourceSpan(_ sourceSpan: SourceSpan)

    /// Return definitions parsed by this parser. The definitions returned here can later be
    /// accessed during inline parsing via `InlineParserContext.getDefinition`.
    func getDefinitions() -> [any AnyDefinitionMap]

    func closeBlock()

    func parseInlines(_ inlineParser: InlineParser)
}
