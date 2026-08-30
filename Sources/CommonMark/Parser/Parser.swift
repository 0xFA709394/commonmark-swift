/// Parses input text to a tree of nodes.
///
/// Create a parser with `Parser()` or configure it with a ``Configuration`` value. Example:
///
///     let parser = Parser { configuration in
///         configuration.includeSourceSpans = .blocksAndInlines
///     }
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
    @available(*, deprecated, message: "use Parser(configuration:)")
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
    ///
    /// 保留为 `ParserExtension.extend(parserBuilder:)` 协议的配置载体以及 `Parser` 的
    /// 内部构造引擎;其公开配置方法已全部 deprecated——直接配置请改用
    /// ``Parser/Configuration`` + `Parser(configuration:)`。
    ///
    /// 注意:类本身不标 deprecated。`ParserExtension` 协议签名仍引用本类型,而 Swift
    /// 无法在用例处抑制 deprecation warning;标在类上会让协议声明与所有扩展模块的
    /// `extend` 实现产生不可消除的警告。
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
        @available(*, deprecated, message: "use Parser(configuration:)")
        public func build() -> Parser {
            Parser(self)
        }

        /// - Parameter extensions: extensions to use on this parser
        @available(*, deprecated, message: "use Parser(configuration:)")
        @discardableResult
        public func extensions(_ extensions: [any Extension]) -> Builder {
            _applyExtensions(extensions)
            return self
        }

        /// 内部实现:应用扩展(各 `ParserExtension` 的 extend 副作用向 custom 列表注册组件)。
        func _applyExtensions(_ extensions: [any Extension]) {
            for ext in extensions {
                if let parserExtension = ext as? any ParserExtension {
                    parserExtension.extend(parserBuilder: self)
                }
            }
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
        @available(*, deprecated, message: "use Parser(configuration:)")
        @discardableResult
        public func enabledBlockTypes(_ enabledBlockTypes: [Block.Type]) -> Builder {
            _setEnabledBlockTypes(enabledBlockTypes)
            return self
        }

        /// 内部实现:校验并按核心类型的规范顺序存储,保证工厂优先级确定。
        func _setEnabledBlockTypes(_ enabledBlockTypes: [Block.Type]) {
            DocumentParser.checkEnabledBlockTypes(enabledBlockTypes)
            let requested = enabledBlockTypes.map(ObjectIdentifier.init)
            self.enabledBlockTypes = DocumentParser.defaultBlockParserTypes.filter {
                requested.contains(ObjectIdentifier($0))
            }
        }

        /// Whether to calculate source positions for parsed `Node`s, see `Node.sourceSpans`.
        ///
        /// By default, source spans are disabled.
        @available(*, deprecated, message: "use Parser(configuration:)")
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
        @available(*, deprecated, message: "use Parser(configuration:)")
        @discardableResult
        public func maxOpenBlockParsers(_ maxOpenBlockParsers: Int) -> Builder {
            _setMaxOpenBlockParsers(maxOpenBlockParsers)
            return self
        }

        /// 内部实现:前置校验非负,供 Configuration 路径与 deprecated 公开方法共用。
        func _setMaxOpenBlockParsers(_ maxOpenBlockParsers: Int) {
            precondition(maxOpenBlockParsers >= 0, "maxOpenBlockParsers must be >= 0")
            self.maxOpenBlockParsers = maxOpenBlockParsers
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
        @available(*, deprecated, message: "use Parser(configuration:)")
        @discardableResult
        public func maxInlineNesting(_ maxInlineNesting: Int) -> Builder {
            _setMaxInlineNesting(maxInlineNesting)
            return self
        }

        /// 内部实现:前置校验非负,供 Configuration 路径与 deprecated 公开方法共用。
        func _setMaxInlineNesting(_ maxInlineNesting: Int) {
            precondition(maxInlineNesting >= 0, "maxInlineNesting must be >= 0")
            self.maxInlineNesting = maxInlineNesting
        }

        /// Add a custom block parser factory.
        ///
        /// Note that custom factories are applied *before* the built-in factories. This is so
        /// that extensions can change how some syntax is parsed that would otherwise be handled
        /// by built-in factories. "With great power comes great responsibility."
        @available(*, deprecated, message: "use Parser(configuration:)")
        @discardableResult
        public func customBlockParserFactory(_ blockParserFactory: any BlockParserFactory) -> Builder {
            _appendBlockParserFactory(blockParserFactory)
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
        @available(*, deprecated, message: "use Parser(configuration:)")
        @discardableResult
        public func customInlineContentParserFactory(
            _ inlineContentParserFactory: any InlineContentParserFactory
        ) -> Builder {
            _appendInlineContentParserFactory(inlineContentParserFactory)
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
        @available(*, deprecated, message: "use Parser(configuration:)")
        @discardableResult
        public func customDelimiterProcessor(_ delimiterProcessor: any DelimiterProcessor) -> Builder {
            _appendDelimiterProcessor(delimiterProcessor)
            return self
        }

        /// Add a custom link/image processor for inline parsing.
        ///
        /// Multiple link processors can be added, and will be tried in order in which they were
        /// added. If no link processor applies, the normal behavior applies. That means these
        /// can override built-in link parsing.
        @available(*, deprecated, message: "use Parser(configuration:)")
        @discardableResult
        public func linkProcessor(_ linkProcessor: any LinkProcessor) -> Builder {
            _appendLinkProcessor(linkProcessor)
            return self
        }

        /// Add a custom link marker for link processing. A link marker is a character like `!`
        /// which, if it appears before the `[` of a link, changes the meaning of the link.
        @available(*, deprecated, message: "use Parser(configuration:)")
        @discardableResult
        public func linkMarker(_ linkMarker: Character) -> Builder {
            _insertLinkMarker(linkMarker)
            return self
        }

        @available(*, deprecated, message: "use Parser(configuration:)")
        @discardableResult
        public func postProcessor(_ postProcessor: any PostProcessor) -> Builder {
            _appendPostProcessor(postProcessor)
            return self
        }

        /// Overrides the parser used for inline markdown processing.
        ///
        /// Note that if this method is not called, the default implementation will be used.
        @available(*, deprecated, message: "use Parser(configuration:)")
        @discardableResult
        public func inlineParserFactory(_ inlineParserFactory: any InlineParserFactory) -> Builder {
            self.inlineParserFactory = inlineParserFactory
            return self
        }

        // MARK: - 框架内部追加方法

        // 供 `ParserExtension.extend(parserBuilder:)` 实现调用——包括本仓库各扩展模块
        // 与第三方扩展作者(扩展位于独立 Swift 模块,internal 不可见,故为 public
        // 下划线命名;对应的 public 链式方法已 deprecated)。非扩展实现场景请勿使用:
        // 配置解析器请用 ``Parser/Configuration`` + `Parser(configuration:)`。

        public func _appendBlockParserFactory(_ blockParserFactory: any BlockParserFactory) {
            blockParserFactories.append(blockParserFactory)
        }

        public func _appendInlineContentParserFactory(
            _ inlineContentParserFactory: any InlineContentParserFactory
        ) {
            inlineContentParserFactories.append(inlineContentParserFactory)
        }

        public func _appendDelimiterProcessor(_ delimiterProcessor: any DelimiterProcessor) {
            delimiterProcessors.append(delimiterProcessor)
        }

        public func _appendLinkProcessor(_ linkProcessor: any LinkProcessor) {
            linkProcessors.append(linkProcessor)
        }

        public func _insertLinkMarker(_ linkMarker: Character) {
            linkMarkers.insert(linkMarker)
        }

        public func _appendPostProcessor(_ postProcessor: any PostProcessor) {
            postProcessors.append(postProcessor)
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

extension Parser {
    /// 解析器配置(值类型)。组装后传入 `Parser(configuration:)`。
    ///
    /// 注意:`extensions` 最先应用(其 extend 副作用进入各 custom 列表),
    /// 然后才追加 `customXxx` 数组——即扩展注册的组件排在显式注册之前。
    public struct Configuration {
        public var extensions: [any Extension] = []
        /// 传入 `Parser(configuration:)` 时会校验合法性并按核心类型的规范顺序规范化存储。
        public var enabledBlockTypes: [Block.Type] = DocumentParser.defaultBlockParserTypes
        public var includeSourceSpans: IncludeSourceSpans = .none
        public var maxOpenBlockParsers = 100
        public var maxInlineNesting = 100
        public var customBlockParserFactories: [any BlockParserFactory] = []
        public var customInlineContentParserFactories: [any InlineContentParserFactory] = []
        public var customDelimiterProcessors: [any DelimiterProcessor] = []
        public var linkProcessors: [any LinkProcessor] = []
        public var linkMarkers: Set<Character> = []
        public var postProcessors: [any PostProcessor] = []
        public var inlineParserFactory: (any InlineParserFactory)?

        public init() {}
    }

    public convenience init() {
        self.init(configuration: Configuration())
    }

    public convenience init(_ configure: (inout Configuration) -> Void) {
        var configuration = Configuration()
        configure(&configuration)
        self.init(configuration: configuration)
    }

    public convenience init(configuration: Configuration) {
        let builder = Builder()
        // 复用 Builder 的校验与规范化(非 deprecated 的内部实现)
        builder._setEnabledBlockTypes(configuration.enabledBlockTypes)
        builder.includeSourceSpans = configuration.includeSourceSpans
        builder._setMaxOpenBlockParsers(configuration.maxOpenBlockParsers)
        builder._setMaxInlineNesting(configuration.maxInlineNesting)
        builder.inlineParserFactory = configuration.inlineParserFactory
        // 扩展先应用(副作用注册 custom 组件)
        builder._applyExtensions(configuration.extensions)
        // 显式注册排在扩展之后
        configuration.customBlockParserFactories.forEach { builder.blockParserFactories.append($0) }
        configuration.customInlineContentParserFactories.forEach {
            builder.inlineContentParserFactories.append($0)
        }
        configuration.customDelimiterProcessors.forEach { builder.delimiterProcessors.append($0) }
        configuration.linkProcessors.forEach { builder.linkProcessors.append($0) }
        configuration.linkMarkers.forEach { builder.linkMarkers.insert($0) }
        configuration.postProcessors.forEach { builder.postProcessors.append($0) }
        self.init(builder)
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
