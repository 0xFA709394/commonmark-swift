/// Context for inline parsing.
///
/// 移植自 org.commonmark.parser.InlineParserContext。
/// 本协议不应由客户端实现。
public protocol InlineParserContext {
    /// custom inline content parsers that have been configured with
    /// `Parser.Builder.customInlineContentParserFactory(_:)`
    var customInlineContentParserFactories: [any InlineContentParserFactory] { get }

    /// custom delimiter processors that have been configured with
    /// `Parser.Builder.customDelimiterProcessor(_:)`
    var customDelimiterProcessors: [any DelimiterProcessor] { get }

    /// custom link processors that have been configured with `Parser.Builder.linkProcessor`
    var customLinkProcessors: [any LinkProcessor] { get }

    /// custom link markers that have been configured with `Parser.Builder.linkMarker`
    var customLinkMarkers: Set<Character> { get }

    /// the limit configured with `Parser.Builder.maxInlineNesting`
    var maxInlineNesting: Int { get }

    /// Look up a `LinkReferenceDefinition` for a given label.
    ///
    /// Note that the passed in label does not need to be normalized; implementations are
    /// responsible for doing the normalization before lookup.
    @available(*, deprecated, message: "use definition(of:for:) with LinkReferenceDefinition instead")
    func getLinkReferenceDefinition(_ label: String) -> LinkReferenceDefinition?

    /// Look up a definition of a type for a given label.
    ///
    /// Note that the passed in label does not need to be normalized; implementations are
    /// responsible for doing the normalization before lookup.
    ///
    /// - Returns: the definition if one exists, nil otherwise
    func definition<D>(of type: D.Type, for label: String) -> D?

    @available(*, deprecated, renamed: "definition(of:for:)")
    func getDefinition<D>(_ type: D.Type, _ label: String) -> D?
}

extension InlineParserContext {
    /// Compatibility with implementations that still provide `getDefinition(_:_:)`.
    public func definition<D>(of type: D.Type, for label: String) -> D? {
        getDefinition(type, label)
    }

    /// Allow implementations to provide only `definition(of:for:)`.
    @available(*, deprecated, renamed: "definition(of:for:)")
    public func getDefinition<D>(_ type: D.Type, _ label: String) -> D? {
        definition(of: type, for: label)
    }
}
