/// Parser for a type of inline content. Registered via an `InlineContentParserFactory` and
/// created by its `create()` method. The lifetime of this is tied to each inline content
/// snippet that is parsed, as a new instance is created for each.
///
/// 移植自 org.commonmark.parser.beta.InlineContentParser
public protocol InlineContentParser {
    @available(*, deprecated, renamed: "parse(_:)")
    func tryParse(_ inlineParserState: InlineParserState) -> ParsedInline?

    /// Try to parse inline content starting from the current position. Note that the character
    /// at the current position is one of `InlineContentParserFactory.triggerCharacters` of the
    /// factory that created this parser.
    ///
    /// For a given inline content snippet that is being parsed, this method can be called
    /// multiple times: each time a trigger character is encountered.
    ///
    /// - Parameter inlineParserState: the current state of the inline parser
    /// - Returns: the result of parsing; can indicate that this parser is not interested, or
    ///   that parsing was successful
    func parse(_ inlineParserState: InlineParserState) -> ParsedInline?
}

extension InlineContentParser {
    /// 新需求的默认实现:转发到旧方法以兼容未迁移的实现者。
    /// 此调用是兼容层 trampoline,会产生 1 处预期 deprecation warning。
    public func parse(_ inlineParserState: InlineParserState) -> ParsedInline? {
        tryParse(inlineParserState)
    }

    /// 旧需求的默认实现:转发到新方法,使只实现 `parse(_:)` 的实现者仍满足协议。
    @available(*, deprecated, renamed: "parse(_:)")
    public func tryParse(_ inlineParserState: InlineParserState) -> ParsedInline? {
        parse(inlineParserState)
    }
}
