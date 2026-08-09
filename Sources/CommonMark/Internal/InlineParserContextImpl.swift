/// 移植自 org.commonmark.internal.InlineParserContextImpl
final class InlineParserContextImpl: InlineParserContext {

    private let inlineContentParserFactories: [any InlineContentParserFactory]
    private let delimiterProcessors: [any DelimiterProcessor]
    private let linkProcessors: [any LinkProcessor]
    private let linkMarkers: Set<Character>
    private let maxInlineNestingLimit: Int
    private let definitions: Definitions

    init(
        _ inlineContentParserFactories: [any InlineContentParserFactory],
        _ delimiterProcessors: [any DelimiterProcessor],
        _ linkProcessors: [any LinkProcessor],
        _ linkMarkers: Set<Character>,
        _ maxInlineNesting: Int,
        _ definitions: Definitions
    ) {
        self.inlineContentParserFactories = inlineContentParserFactories
        self.delimiterProcessors = delimiterProcessors
        self.linkProcessors = linkProcessors
        self.linkMarkers = linkMarkers
        self.maxInlineNestingLimit = maxInlineNesting
        self.definitions = definitions
    }

    var customInlineContentParserFactories: [any InlineContentParserFactory] {
        inlineContentParserFactories
    }

    var customDelimiterProcessors: [any DelimiterProcessor] {
        delimiterProcessors
    }

    var customLinkProcessors: [any LinkProcessor] {
        linkProcessors
    }

    var customLinkMarkers: Set<Character> {
        linkMarkers
    }

    var maxInlineNesting: Int {
        maxInlineNestingLimit
    }

    @available(*, deprecated, message: "use getDefinition(_:_:) with LinkReferenceDefinition instead")
    func getLinkReferenceDefinition(_ label: String) -> LinkReferenceDefinition? {
        definitions.getDefinition(LinkReferenceDefinition.self, label)
    }

    func getDefinition<D>(_ type: D.Type, _ label: String) -> D? {
        definitions.getDefinition(type, label)
    }
}
