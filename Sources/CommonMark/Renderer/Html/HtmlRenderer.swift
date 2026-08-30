/// Renders a tree of nodes to HTML.
///
/// Create a renderer with `HtmlRenderer()` or configure it with a ``Configuration`` value. Example:
///
///     let renderer = HtmlRenderer { configuration in
///         configuration.escapeHtml = true
///     }
///     renderer.render(node)
///
/// 移植自 org.commonmark.renderer.html.HtmlRenderer
public final class HtmlRenderer: Renderer {

    private let softbreak: String
    private let escapeHtml: Bool
    private let percentEncodeUrls: Bool
    private let omitSingleParagraphP: Bool
    private let sanitizeUrls: Bool
    private let urlSanitizer: any UrlSanitizer
    private let attributeProviderFactories: [any AttributeProviderFactory]
    private let nodeRendererFactories: [any HtmlNodeRendererFactory]

    private init(_ builder: Builder) {
        self.softbreak = builder.softbreak
        self.escapeHtml = builder.escapeHtml
        self.percentEncodeUrls = builder.percentEncodeUrls
        self.omitSingleParagraphP = builder.omitSingleParagraphP
        self.sanitizeUrls = builder.sanitizeUrls
        self.urlSanitizer = builder.urlSanitizer
        self.attributeProviderFactories = builder.attributeProviderFactories

        var factories = builder.nodeRendererFactories
        // Add as last. This means clients can override the rendering of core nodes if they want.
        factories.append(CoreHtmlNodeRendererFactory())
        self.nodeRendererFactories = factories
    }

    /// Create a new builder for configuring an `HtmlRenderer`.
    @available(*, deprecated, message: "use HtmlRenderer(configuration:)")
    public static func builder() -> Builder {
        Builder()
    }

    public func render(_ node: Node) -> String {
        let buffer = HtmlWriter.Buffer()
        let context = RendererContext(self, htmlWriter: HtmlWriter(buffer))
        // 渲染结束断开 context → map → renderer → context 的 ARC 循环
        defer { context.invalidate() }
        context.beforeRoot(node)
        context.render(node)
        context.afterRoot(node)
        return buffer.value
    }

    /// Builder for configuring an `HtmlRenderer`. See methods for default configuration.
    ///
    /// 保留为 `HtmlRendererExtension.extend(rendererBuilder:)` 协议的配置载体以及
    /// `HtmlRenderer` 的内部构造引擎;其公开配置方法已全部 deprecated——直接配置请
    /// 改用 ``HtmlRenderer/Configuration`` + `HtmlRenderer(configuration:)`。
    ///
    /// 注意:类本身不标 deprecated。`HtmlRendererExtension` 协议签名仍引用本类型,而
    /// Swift 无法在用例处抑制 deprecation warning;标在类上会让协议声明与所有扩展模
    /// 块的 `extend` 实现产生不可消除的警告。
    public final class Builder {

        var softbreak = "\n"
        var escapeHtml = false
        var sanitizeUrls = false
        var urlSanitizer: any UrlSanitizer = DefaultUrlSanitizer()
        var percentEncodeUrls = false
        var omitSingleParagraphP = false
        var attributeProviderFactories: [any AttributeProviderFactory] = []
        var nodeRendererFactories: [any HtmlNodeRendererFactory] = []

        /// - Returns: the configured `HtmlRenderer`
        @available(*, deprecated, message: "use HtmlRenderer(configuration:)")
        public func build() -> HtmlRenderer {
            HtmlRenderer(self)
        }

        /// The HTML to use for rendering a softbreak, defaults to `"\n"` (meaning the rendered
        /// result doesn't have a line break).
        ///
        /// Set it to `"<br>"` (or `"<br />"`) to make them hard breaks.
        ///
        /// Set it to `" "` to ignore line wrapping in the source.
        @available(*, deprecated, message: "use HtmlRenderer(configuration:)")
        @discardableResult
        public func softbreak(_ softbreak: String) -> Builder {
            self.softbreak = softbreak
            return self
        }

        /// Whether `HtmlInline` and `HtmlBlock` should be escaped, defaults to `false`.
        ///
        /// Note that `HtmlInline` is only a tag itself, not the text between an opening tag and
        /// a closing tag. So markup in the text will be parsed as normal and is not affected by
        /// this option.
        @available(*, deprecated, message: "use HtmlRenderer(configuration:)")
        @discardableResult
        public func escapeHtml(_ escapeHtml: Bool) -> Builder {
            self.escapeHtml = escapeHtml
            return self
        }

        /// Whether `Image` src and `Link` href should be sanitized, defaults to `false`.
        @available(*, deprecated, message: "use HtmlRenderer(configuration:)")
        @discardableResult
        public func sanitizeUrls(_ sanitizeUrls: Bool) -> Builder {
            self.sanitizeUrls = sanitizeUrls
            return self
        }

        /// `UrlSanitizer` used to filter URLs if `sanitizeUrls` is true.
        @available(*, deprecated, message: "use HtmlRenderer(configuration:)")
        @discardableResult
        public func urlSanitizer(_ urlSanitizer: any UrlSanitizer) -> Builder {
            self.urlSanitizer = urlSanitizer
            return self
        }

        /// Whether URLs of link or images should be percent-encoded, defaults to `false`.
        ///
        /// If enabled, the following is done:
        ///
        /// - Existing percent-encoded parts are preserved (e.g. "%20" is kept as "%20")
        /// - Reserved characters such as "/" are preserved, except for "[" and "]" (see
        ///   encodeURI in JS)
        /// - Unreserved characters such as "a" are preserved
        /// - Other characters such umlauts are percent-encoded
        @available(*, deprecated, message: "use HtmlRenderer(configuration:)")
        @discardableResult
        public func percentEncodeUrls(_ percentEncodeUrls: Bool) -> Builder {
            self.percentEncodeUrls = percentEncodeUrls
            return self
        }

        /// Whether documents that only contain a single paragraph should be rendered without the
        /// `<p>` tag. Set to `true` to render without the tag; the default of `false` always
        /// renders the tag.
        @available(*, deprecated, message: "use HtmlRenderer(configuration:)")
        @discardableResult
        public func omitSingleParagraphP(_ omitSingleParagraphP: Bool) -> Builder {
            self.omitSingleParagraphP = omitSingleParagraphP
            return self
        }

        /// Add a factory for an attribute provider for adding/changing HTML attributes to the
        /// rendered tags.
        @available(*, deprecated, message: "use HtmlRenderer(configuration:)")
        @discardableResult
        public func attributeProviderFactory(_ attributeProviderFactory: any AttributeProviderFactory) -> Builder {
            _appendAttributeProviderFactory(attributeProviderFactory)
            return self
        }

        /// Add a factory for instantiating a node renderer (done when rendering). This allows to
        /// override the rendering of node types or define rendering for custom node types.
        ///
        /// If multiple node renderers for the same node type are created, the one from the
        /// factory that was added first "wins". (This is how the rendering for core node types
        /// can be overridden; the default rendering comes last.)
        @available(*, deprecated, message: "use HtmlRenderer(configuration:)")
        @discardableResult
        public func nodeRendererFactory(_ nodeRendererFactory: any HtmlNodeRendererFactory) -> Builder {
            _appendNodeRendererFactory(nodeRendererFactory)
            return self
        }

        /// - Parameter extensions: extensions to use on this HTML renderer
        @available(*, deprecated, message: "use HtmlRenderer(configuration:)")
        @discardableResult
        public func extensions(_ extensions: [any Extension]) -> Builder {
            _applyExtensions(extensions)
            return self
        }

        /// 内部实现:应用扩展(各 `HtmlRendererExtension` 的 extend 副作用向 builder
        /// 注册 attribute provider / node renderer 工厂)。
        func _applyExtensions(_ extensions: [any Extension]) {
            for ext in extensions {
                if let htmlRendererExtension = ext as? any HtmlRendererExtension {
                    htmlRendererExtension.extend(rendererBuilder: self)
                }
            }
        }

        // MARK: - 框架内部追加方法

        // 供 `HtmlRendererExtension.extend(rendererBuilder:)` 实现调用——包括本仓库
        // 各扩展模块与第三方扩展作者(扩展位于独立 Swift 模块,internal 不可见,故为
        // public 下划线命名;对应的 public 链式方法已 deprecated)。非扩展实现场景请
        // 勿使用:配置渲染器请用 ``HtmlRenderer/Configuration`` + `HtmlRenderer(configuration:)`。

        public func _appendAttributeProviderFactory(_ attributeProviderFactory: any AttributeProviderFactory) {
            attributeProviderFactories.append(attributeProviderFactory)
        }

        public func _appendNodeRendererFactory(_ nodeRendererFactory: any HtmlNodeRendererFactory) {
            nodeRendererFactories.append(nodeRendererFactory)
        }
    }

    private final class RendererContext: HtmlNodeRendererContext, AttributeProviderContext {

        private let renderer: HtmlRenderer
        let writer: HtmlWriter
        private var attributeProviders: [any AttributeProvider] = []
        private let nodeRendererMap = NodeRendererMap()

        init(_ renderer: HtmlRenderer, htmlWriter: HtmlWriter) {
            self.renderer = renderer
            self.writer = htmlWriter

            for attributeProviderFactory in renderer.attributeProviderFactories {
                attributeProviders.append(attributeProviderFactory.create(self))
            }

            for factory in renderer.nodeRendererFactories {
                let nodeRenderer = factory.create(self)
                nodeRendererMap.add(nodeRenderer)
            }
        }

        var shouldEscapeHtml: Bool { renderer.escapeHtml }

        var shouldOmitSingleParagraphP: Bool { renderer.omitSingleParagraphP }

        var shouldSanitizeUrls: Bool { renderer.sanitizeUrls }

        var urlSanitizer: any UrlSanitizer { renderer.urlSanitizer }

        func encodeUrl(_ url: String) -> String {
            if renderer.percentEncodeUrls {
                return Escaping.percentEncodeUrl(url)
            } else {
                return url
            }
        }

        func extendAttributes(_ node: Node, _ tagName: String, _ attributes: OrderedMap) -> OrderedMap {
            let attrs = attributes.copy()
            setCustomAttributes(node, tagName, attrs)
            return attrs
        }

        var softbreak: String { renderer.softbreak }

        func render(_ node: Node) {
            nodeRendererMap.render(node)
        }

        /// 断链:map/providers 释放后,core renderer 对 context 的强引用不再成环。
        func invalidate() {
            nodeRendererMap.invalidate()
            attributeProviders = []
        }

        func beforeRoot(_ node: Node) {
            nodeRendererMap.beforeRoot(node)
        }

        func afterRoot(_ node: Node) {
            nodeRendererMap.afterRoot(node)
        }

        private func setCustomAttributes(_ node: Node, _ tagName: String, _ attrs: OrderedMap) {
            for attributeProvider in attributeProviders {
                attributeProvider.setAttributes(node, tagName, attrs)
            }
        }
    }
}

extension HtmlRenderer {
    /// HTML 渲染器配置(值类型)。组装后传入 `HtmlRenderer(configuration:)`。
    ///
    /// 注意:`extensions` 最先应用(其 extend 副作用注册 attribute provider /
    /// node renderer 工厂),然后才追加 `attributeProviderFactories` /
    /// `nodeRendererFactories` 数组——即扩展注册的组件排在显式注册之前。
    public struct Configuration {
        public var softbreak = "\n"
        public var escapeHtml = false
        public var sanitizeUrls = false
        public var urlSanitizer: any UrlSanitizer = DefaultUrlSanitizer()
        public var percentEncodeUrls = false
        public var omitSingleParagraphP = false
        public var attributeProviderFactories: [any AttributeProviderFactory] = []
        public var nodeRendererFactories: [any HtmlNodeRendererFactory] = []
        public var extensions: [any Extension] = []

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
        builder.softbreak = configuration.softbreak
        builder.escapeHtml = configuration.escapeHtml
        builder.sanitizeUrls = configuration.sanitizeUrls
        builder.urlSanitizer = configuration.urlSanitizer
        builder.percentEncodeUrls = configuration.percentEncodeUrls
        builder.omitSingleParagraphP = configuration.omitSingleParagraphP
        // 扩展先应用(副作用注册工厂),与 Builder 链式中 extensions 在前的用法一致
        builder._applyExtensions(configuration.extensions)
        // 显式注册排在扩展之后
        configuration.attributeProviderFactories.forEach { builder._appendAttributeProviderFactory($0) }
        configuration.nodeRendererFactories.forEach { builder._appendNodeRendererFactory($0) }
        self.init(builder)
    }
}

/// Extension for `HtmlRenderer`.
///
/// 移植自 org.commonmark.renderer.html.HtmlRenderer.HtmlRendererExtension
public protocol HtmlRendererExtension: Extension {
    func extend(rendererBuilder: HtmlRenderer.Builder)
}

/// Java: `CoreHtmlNodeRenderer::new` 方法引用
private struct CoreHtmlNodeRendererFactory: HtmlNodeRendererFactory {
    func create(_ context: any HtmlNodeRendererContext) -> NodeRenderer {
        CoreHtmlNodeRenderer(context)
    }
}
