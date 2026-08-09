/// Parses input text to a tree of nodes.
///
/// Start with the `builder` method, configure the parser and build it. Example:
///
///     let parser = Parser.builder().build()
///     let document = parser.parse("input text")
///
/// 移植自 org.commonmark.parser.Parser
public final class Parser {

    private let blockParserFactories: [any BlockParserFactory]
    private let inlineContentParserFactories: [any InlineContentParserFactory]
    private let delimiterProcessors: [any DelimiterProcessor]
    private let linkProcessors: [any LinkProcessor]
    private let linkMarkers: Set<Character>
    private let inlineParserFactory: any InlineParserFactory
    private let postProcessors: [any PostProcessor]
    private let includeSourceSpans: IncludeSourceSpans
    private let maxOpenBlockParsers: Int
    private let maxInlineNesting: Int

    private init(_ builder: Builder) {
        self.blockParserFactories = DocumentParser.calculateBlockParserFactories(
            builder.blockParserFactories, builder.enabledBlockTypes)
        self.inlineParserFactory = builder.getInlineParserFactory()
        self.postProcessors = builder.postProcessors
        self.inlineContentParserFactories = builder.inlineContentParserFactories
        self.delimiterProcessors = builder.delimiterProcessors
        self.linkProcessors = builder.linkProcessors
        self.linkMarkers = builder.linkMarkers
        self.includeSourceSpans = builder.includeSourceSpans
        self.maxOpenBlockParsers = builder.maxOpenBlockParsers
        self.maxInlineNesting = builder.maxInlineNesting

        // Try to construct an inline parser. Invalid configuration might result in an error,
        // which we want to detect as soon as possible.
        let context = InlineParserContextImpl(
            inlineContentParserFactories,
            delimiterProcessors,
            linkProcessors,
            linkMarkers,
            maxInlineNesting,
            Definitions())
        _ = inlineParserFactory.create(context)
    }

    /// Create a new builder for configuring a `Parser`.
    public static func builder() -> Builder {
        Builder()
    }

    /// Parse the specified input text into a tree of nodes.
    ///
    /// This method is thread-safe (a new parser state is used for each invocation).
    ///
    /// - Parameter input: the text to parse
    /// - Returns: the root node
    public func parse(_ input: String) -> Node {
        let documentParser = createDocumentParser()
        let document = documentParser.parse(input)
        return postProcess(document)
    }

    private func createDocumentParser() -> DocumentParser {
        DocumentParser(
            blockParserFactories,
            inlineParserFactory,
            inlineContentParserFactories,
            delimiterProcessors,
            linkProcessors,
            linkMarkers,
            includeSourceSpans,
            maxOpenBlockParsers,
            maxInlineNesting)
    }

    private func postProcess(_ document: Node) -> Node {
        var document = document
        for postProcessor in postProcessors {
            document = postProcessor.process(document)
        }
        return document
    }

    /// Builder for configuring a `Parser`.
    public final class Builder {
        var blockParserFactories: [any BlockParserFactory] = []
        var inlineContentParserFactories: [any InlineContentParserFactory] = []
        var delimiterProcessors: [any DelimiterProcessor] = []
        var linkProcessors: [any LinkProcessor] = []
        var postProcessors: [any PostProcessor] = []
        var linkMarkers: Set<Character> = []
        var enabledBlockTypes: [Block.Type] = DocumentParser.defaultBlockParserTypes
        var inlineParserFactory: (any InlineParserFactory)?
        var includeSourceSpans: IncludeSourceSpans = .none
        var maxOpenBlockParsers = 100
        var maxInlineNesting = 100

        /// - Returns: the configured `Parser`
        public func build() -> Parser {
            Parser(self)
        }

        /// - Parameter extensions: extensions to use on this parser
        @discardableResult
        public func extensions(_ extensions: [any Extension]) -> Builder {
            for ext in extensions {
                if let parserExtension = ext as? any ParserExtension {
                    parserExtension.extend(parserBuilder: self)
                }
            }
            return self
        }

        /// Describe the list of markdown features the parser will recognize and parse.
        ///
        /// By default, CommonMark will recognize and parse the full set of "block" elements.
        /// To parse only a subset of the features, pass a list of each feature's associated
        /// `Block` class.
        ///
        /// 偏差说明:Java 参数为 `Set<Class<? extends Block>>`(元类型在 Swift 中不能入
        /// Set);Swift 版为 `[Block.Type]`,内部按核心类型的规范顺序存储(与 Java 默认
        /// LinkedHashSet 的迭代序语义一致且确定)。
        @discardableResult
        public func enabledBlockTypes(_ enabledBlockTypes: [Block.Type]) -> Builder {
            DocumentParser.checkEnabledBlockTypes(enabledBlockTypes)
            // 按核心类型的规范顺序存储,保证工厂优先级确定
            let requested = enabledBlockTypes.map(ObjectIdentifier.init)
            self.enabledBlockTypes = DocumentParser.defaultBlockParserTypes.filter {
                requested.contains(ObjectIdentifier($0))
            }
            return self
        }

        /// Whether to calculate source positions for parsed `Node`s, see `Node.sourceSpans`.
        ///
        /// By default, source spans are disabled.
        @discardableResult
        public func includeSourceSpans(_ includeSourceSpans: IncludeSourceSpans) -> Builder {
            self.includeSourceSpans = includeSourceSpans
            return self
        }

        /// Limit how many block parsers may be open at once while parsing.
        ///
        /// Once the limit is reached, additional block starts are treated as plain text instead
        /// of creating deeper nested block structure. The document root parser is not counted.
        ///
        /// The default is 100; use `Int.max` for no limit.
        @discardableResult
        public func maxOpenBlockParsers(_ maxOpenBlockParsers: Int) -> Builder {
            precondition(maxOpenBlockParsers >= 0, "maxOpenBlockParsers must be >= 0")
            self.maxOpenBlockParsers = maxOpenBlockParsers
            return self
        }

        /// Limit how deeply inline nodes may nest inside each other while parsing, to protect
        /// against malicious input. This covers emphasis-like delimiters (e.g. `*` or the ins
        /// extension's `+`) as well as images, both of which can nest arbitrarily deep for a
        /// small amount of input.
        ///
        /// Once the limit is reached, the delimiters or brackets that would nest another level
        /// are treated as plain text instead. Note that the limit applies to the nesting of the
        /// resulting nodes, no matter which of the above (or which combination of them) produced
        /// it.
        ///
        /// The default is 100; use `Int.max` for no limit.
        @discardableResult
        public func maxInlineNesting(_ maxInlineNesting: Int) -> Builder {
            precondition(maxInlineNesting >= 0, "maxInlineNesting must be >= 0")
            self.maxInlineNesting = maxInlineNesting
            return self
        }

        /// Add a custom block parser factory.
        ///
        /// Note that custom factories are applied *before* the built-in factories. This is so
        /// that extensions can change how some syntax is parsed that would otherwise be handled
        /// by built-in factories. "With great power comes great responsibility."
        @discardableResult
        public func customBlockParserFactory(_ blockParserFactory: any BlockParserFactory) -> Builder {
            blockParserFactories.append(blockParserFactory)
            return self
        }

        /// Add a factory for a custom inline content parser, for extending inline parsing or
        /// overriding built-in parsing.
        ///
        /// Note that parsers are triggered based on a special character as specified by
        /// `InlineContentParserFactory.triggerCharacters`. It is possible to register multiple
        /// parsers for the same character, or even for some built-in special character such as
        /// `` ` ``. The custom parsers are tried first in order in which they are registered,
        /// and then the built-in ones.
        @discardableResult
        public func customInlineContentParserFactory(
            _ inlineContentParserFactory: any InlineContentParserFactory
        ) -> Builder {
            inlineContentParserFactories.append(inlineContentParserFactory)
            return self
        }

        /// Add a custom delimiter processor for inline parsing.
        ///
        /// Note that multiple delimiter processors with the same characters can be added, as long
        /// as they have a different minimum length. In that case, the processor with the shortest
        /// matching length is used. Adding more than one delimiter processor with the same
        /// character and minimum length is invalid.
        ///
        /// If you want more control over how parsing is done, you might want to use
        /// `customInlineContentParserFactory` instead.
        @discardableResult
        public func customDelimiterProcessor(_ delimiterProcessor: any DelimiterProcessor) -> Builder {
            delimiterProcessors.append(delimiterProcessor)
            return self
        }

        /// Add a custom link/image processor for inline parsing.
        ///
        /// Multiple link processors can be added, and will be tried in order in which they were
        /// added. If no link processor applies, the normal behavior applies. That means these
        /// can override built-in link parsing.
        @discardableResult
        public func linkProcessor(_ linkProcessor: any LinkProcessor) -> Builder {
            linkProcessors.append(linkProcessor)
            return self
        }

        /// Add a custom link marker for link processing. A link marker is a character like `!`
        /// which, if it appears before the `[` of a link, changes the meaning of the link.
        @discardableResult
        public func linkMarker(_ linkMarker: Character) -> Builder {
            linkMarkers.insert(linkMarker)
            return self
        }

        @discardableResult
        public func postProcessor(_ postProcessor: any PostProcessor) -> Builder {
            postProcessors.append(postProcessor)
            return self
        }

        /// Overrides the parser used for inline markdown processing.
        ///
        /// Note that if this method is not called, the default implementation will be used.
        @discardableResult
        public func inlineParserFactory(_ inlineParserFactory: any InlineParserFactory) -> Builder {
            self.inlineParserFactory = inlineParserFactory
            return self
        }

        func getInlineParserFactory() -> any InlineParserFactory {
            if let inlineParserFactory = inlineParserFactory {
                return inlineParserFactory
            } else {
                return DefaultInlineParserFactory()
            }
        }
    }
}

/// Extension for `Parser`.
///
/// 移植自 org.commonmark.parser.Parser.ParserExtension
public protocol ParserExtension: Extension {
    func extend(parserBuilder: Parser.Builder)
}

/// Java: `InlineParserImpl::new` 方法引用
private struct DefaultInlineParserFactory: InlineParserFactory {
    func create(_ inlineParserContext: InlineParserContext) -> InlineParser {
        InlineParserImpl(inlineParserContext)
    }
}
