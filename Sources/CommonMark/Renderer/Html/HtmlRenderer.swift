/// Renders a tree of nodes to HTML.
///
/// Start with the `builder` method to configure the renderer. Example:
///
///     let renderer = HtmlRenderer.builder().escapeHtml(true).build()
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
        public func build() -> HtmlRenderer {
            HtmlRenderer(self)
        }

        /// The HTML to use for rendering a softbreak, defaults to `"\n"` (meaning the rendered
        /// result doesn't have a line break).
        ///
        /// Set it to `"<br>"` (or `"<br />"`) to make them hard breaks.
        ///
        /// Set it to `" "` to ignore line wrapping in the source.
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
        @discardableResult
        public func escapeHtml(_ escapeHtml: Bool) -> Builder {
            self.escapeHtml = escapeHtml
            return self
        }

        /// Whether `Image` src and `Link` href should be sanitized, defaults to `false`.
        @discardableResult
        public func sanitizeUrls(_ sanitizeUrls: Bool) -> Builder {
            self.sanitizeUrls = sanitizeUrls
            return self
        }

        /// `UrlSanitizer` used to filter URLs if `sanitizeUrls` is true.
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
        @discardableResult
        public func percentEncodeUrls(_ percentEncodeUrls: Bool) -> Builder {
            self.percentEncodeUrls = percentEncodeUrls
            return self
        }

        /// Whether documents that only contain a single paragraph should be rendered without the
        /// `<p>` tag. Set to `true` to render without the tag; the default of `false` always
        /// renders the tag.
        @discardableResult
        public func omitSingleParagraphP(_ omitSingleParagraphP: Bool) -> Builder {
            self.omitSingleParagraphP = omitSingleParagraphP
            return self
        }

        /// Add a factory for an attribute provider for adding/changing HTML attributes to the
        /// rendered tags.
        @discardableResult
        public func attributeProviderFactory(_ attributeProviderFactory: any AttributeProviderFactory) -> Builder {
            attributeProviderFactories.append(attributeProviderFactory)
            return self
        }

        /// Add a factory for instantiating a node renderer (done when rendering). This allows to
        /// override the rendering of node types or define rendering for custom node types.
        ///
        /// If multiple node renderers for the same node type are created, the one from the
        /// factory that was added first "wins". (This is how the rendering for core node types
        /// can be overridden; the default rendering comes last.)
        @discardableResult
        public func nodeRendererFactory(_ nodeRendererFactory: any HtmlNodeRendererFactory) -> Builder {
            nodeRendererFactories.append(nodeRendererFactory)
            return self
        }

        /// - Parameter extensions: extensions to use on this HTML renderer
        @discardableResult
        public func extensions(_ extensions: [any Extension]) -> Builder {
            for ext in extensions {
                if let htmlRendererExtension = ext as? any HtmlRendererExtension {
                    htmlRendererExtension.extend(rendererBuilder: self)
                }
            }
            return self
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
