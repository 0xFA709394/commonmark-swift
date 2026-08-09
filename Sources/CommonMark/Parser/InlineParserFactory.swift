/// Factory for custom inline parser.
///
/// 移植自 org.commonmark.parser.InlineParserFactory
public protocol InlineParserFactory {
    /// Create an `InlineParser` to use for parsing inlines. This is called once per parsed
    /// document.
    func create(_ inlineParserContext: InlineParserContext) -> InlineParser
}
