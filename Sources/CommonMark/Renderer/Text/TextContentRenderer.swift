/// Renders nodes to plain text content with minimal markup-like additions.
///
/// 移植自 org.commonmark.renderer.text.TextContentRenderer
public final class TextContentRenderer: Renderer {

    private let lineBreakRendering: LineBreakRendering
    private let nodeRendererFactories: [any TextContentNodeRendererFactory]

    private init(_ builder: Builder) {
        self.lineBreakRendering = builder.lineBreakRendering

        var factories = builder.nodeRendererFactories
        // Add as last. This means clients can override the rendering of core nodes if they want.
        factories.append(CoreTextContentNodeRendererFactory())
        self.nodeRendererFactories = factories
    }

    /// Create a new builder for configuring a `TextContentRenderer`.
    public static func builder() -> Builder {
        Builder()
    }

    public func render(_ node: Node) -> String {
        let buffer = TextContentWriter.Buffer()
        let context = RendererContext(self, textContentWriter: TextContentWriter(buffer, lineBreakRendering))
        // 渲染结束断开 context → map → renderer → context 的 ARC 循环
        defer { context.invalidate() }
        context.render(node)
        return buffer.value
    }

    /// Builder for configuring a `TextContentRenderer`. See methods for default configuration.
    public final class Builder {

        var nodeRendererFactories: [any TextContentNodeRendererFactory] = []
        var lineBreakRendering = LineBreakRendering.compact

        /// - Returns: the configured `TextContentRenderer`
        public func build() -> TextContentRenderer {
            TextContentRenderer(self)
        }

        /// Configure how line breaks (newlines) are rendered, see `LineBreakRendering`. The
        /// default is `.compact`.
        @discardableResult
        public func lineBreakRendering(_ lineBreakRendering: LineBreakRendering) -> Builder {
            self.lineBreakRendering = lineBreakRendering
            return self
        }

        /// Set the value of flag for stripping new lines.
        ///
        /// - Parameter stripNewlines: true for stripping new lines and render text as
        ///   "single line", false for keeping all line breaks
        @available(*, deprecated, message: "use lineBreakRendering(_:) with .strip instead")
        @discardableResult
        public func stripNewlines(_ stripNewlines: Bool) -> Builder {
            lineBreakRendering = stripNewlines ? .strip : .compact
            return self
        }

        /// Add a factory for instantiating a node renderer (done when rendering). This allows to
        /// override the rendering of node types or define rendering for custom node types.
        ///
        /// If multiple node renderers for the same node type are created, the one from the
        /// factory that was added first "wins". (This is how the rendering for core node types
        /// can be overridden; the default rendering comes last.)
        @discardableResult
        public func nodeRendererFactory(_ nodeRendererFactory: any TextContentNodeRendererFactory) -> Builder {
            nodeRendererFactories.append(nodeRendererFactory)
            return self
        }

        /// - Parameter extensions: extensions to use on this text content renderer
        @discardableResult
        public func extensions(_ extensions: [any Extension]) -> Builder {
            for ext in extensions {
                if let textContentRendererExtension = ext as? any TextContentRendererExtension {
                    textContentRendererExtension.extend(rendererBuilder: self)
                }
            }
            return self
        }
    }

    private final class RendererContext: TextContentNodeRendererContext {
        let writer: TextContentWriter
        private let nodeRendererMap = NodeRendererMap()
        private let renderer: TextContentRenderer

        init(_ renderer: TextContentRenderer, textContentWriter: TextContentWriter) {
            self.renderer = renderer
            self.writer = textContentWriter

            for factory in renderer.nodeRendererFactories {
                let nodeRenderer = factory.create(self)
                nodeRendererMap.add(nodeRenderer)
            }
        }

        var lineBreakRendering: LineBreakRendering { renderer.lineBreakRendering }

        var stripNewlines: Bool {
            renderer.lineBreakRendering == .strip
        }

        func render(_ node: Node) {
            nodeRendererMap.render(node)
        }

        /// 断链:map 释放后,core renderer 对 context 的强引用不再成环。
        func invalidate() {
            nodeRendererMap.invalidate()
        }
    }
}

/// Extension for `TextContentRenderer`.
///
/// 移植自 org.commonmark.renderer.text.TextContentRenderer.TextContentRendererExtension
public protocol TextContentRendererExtension: Extension {
    func extend(rendererBuilder: TextContentRenderer.Builder)
}

/// Java: `CoreTextContentNodeRenderer::new` 方法引用
private struct CoreTextContentNodeRendererFactory: TextContentNodeRendererFactory {
    func create(_ context: TextContentNodeRendererContext) -> NodeRenderer {
        CoreTextContentNodeRenderer(context)
    }
}
