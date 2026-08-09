/// A factory for extending inline content parsing.
///
/// See `Parser.Builder.customInlineContentParserFactory` for how to register it.
///
/// 移植自 org.commonmark.parser.beta.InlineContentParserFactory
public protocol InlineContentParserFactory {
    /// An inline content parser needs to have a special "trigger" character which activates it.
    /// When this character is encountered during inline parsing, `InlineContentParser.tryParse`
    /// is called with the current parser state. It can also register for more than one trigger
    /// character.
    var triggerCharacters: Set<Character> { get }

    /// Create an `InlineContentParser` that will do the parsing. Create is called once per
    /// text snippet of inline content inside block structures, and then called each time a
    /// trigger character is encountered.
    func create() -> InlineContentParser
}
