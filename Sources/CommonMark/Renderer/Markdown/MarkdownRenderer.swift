/// Renders nodes to Markdown (CommonMark syntax); use `builder()` to create a renderer.
///
/// Note that it doesn't currently preserve the exact syntax of the original input Markdown (if
/// any):
///
/// - Headings are output as ATX headings if possible (multi-line headings need Setext headings)
/// - Links are always rendered as inline links (no support for reference links yet)
/// - Escaping might be over-eager, e.g. a plain `*` might be escaped even though it doesn't
///   need to be in that particular context
/// - Leading whitespace in paragraphs is not preserved
///
/// However, it should produce Markdown that is semantically equivalent to the input, i.e. if the
/// Markdown was parsed again and compared against the original AST, it should be the same (minus
/// bugs).
///
/// 移植自 org.commonmark.renderer.markdown.MarkdownRenderer
public final class MarkdownRenderer: Renderer {

    private let lineSeparator: String
    private let nodeRendererFactories: [any MarkdownNodeRendererFactory]

    private init(_ builder: Builder) {
        self.lineSeparator = builder.lineSeparator

        var factories = builder.nodeRendererFactories
        // Add as last. This means clients can override the rendering of core nodes if they want.
        factories.append(CoreMarkdownNodeRendererFactory())
        self.nodeRendererFactories = factories
    }

    /// Create a new builder for configuring a `MarkdownRenderer`.
    public static func builder() -> Builder {
        Builder()
    }

    public func render(_ node: Node) -> String {
        let buffer = MarkdownWriter.Buffer()
        let context = RendererContext(self, writer: MarkdownWriter(buffer, lineSeparator))
        // 渲染结束断开 context → map → renderer → context 的 ARC 循环
        defer { context.invalidate() }
        context.render(node)
        return buffer.value
    }

    /// Builder for configuring a `MarkdownRenderer`. See methods for default configuration.
    public final class Builder {

        var lineSeparator = "\n"
        var nodeRendererFactories: [any MarkdownNodeRendererFactory] = []

        /// - Returns: the configured `MarkdownRenderer`
        public func build() -> MarkdownRenderer {
            MarkdownRenderer(self)
        }

        /// Set the line separator (line terminator) that the writer should use. The default is
        /// a newline (`\n`) on all systems.
        @discardableResult
        public func lineSeparator(_ lineSeparator: String) -> Builder {
            self.lineSeparator = lineSeparator
            return self
        }

        /// Add a factory for instantiating a node renderer (done when rendering). This allows to
        /// override the rendering of node types or define rendering for custom node types.
        ///
        /// If multiple node renderers for the same node type are created, the one from the
        /// factory that was added first "wins". (This is how the rendering for core node types
        /// can be overridden; the default rendering comes last.)
        @discardableResult
        public func nodeRendererFactory(_ nodeRendererFactory: any MarkdownNodeRendererFactory) -> Builder {
            nodeRendererFactories.append(nodeRendererFactory)
            return self
        }

        /// - Parameter extensions: extensions to use on this renderer
        @discardableResult
        public func extensions(_ extensions: [any Extension]) -> Builder {
            for ext in extensions {
                if let markdownRendererExtension = ext as? any MarkdownRendererExtension {
                    markdownRendererExtension.extend(rendererBuilder: self)
                }
            }
            return self
        }
    }

    private final class RendererContext: MarkdownNodeRendererContext {
        let writer: MarkdownWriter
        private let nodeRendererMap = NodeRendererMap()
        let specialCharacters: Set<Character>

        init(_ renderer: MarkdownRenderer, writer: MarkdownWriter) {
            // Set fields that are used by interface
            self.writer = writer
            var escapes = Set<Character>()
            for factory in renderer.nodeRendererFactories {
                escapes.formUnion(factory.specialCharacters)
            }
            specialCharacters = escapes

            for factory in renderer.nodeRendererFactories {
                // Pass in this as context here, which uses the fields set above
                let nodeRenderer = factory.create(self)
                nodeRendererMap.add(nodeRenderer)
            }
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

/// Extension for `MarkdownRenderer` for rendering custom nodes.
///
/// 移植自 org.commonmark.renderer.markdown.MarkdownRenderer.MarkdownRendererExtension
public protocol MarkdownRendererExtension: Extension {
    /// Extend Markdown rendering, usually by registering custom node renderers using
    /// `Builder.nodeRendererFactory`.
    func extend(rendererBuilder: MarkdownRenderer.Builder)
}

/// Java 匿名 MarkdownNodeRendererFactory(CoreMarkdownNodeRenderer::new)
private struct CoreMarkdownNodeRendererFactory: MarkdownNodeRendererFactory {
    func create(_ context: MarkdownNodeRendererContext) -> NodeRenderer {
        CoreMarkdownNodeRenderer(context)
    }

    var specialCharacters: Set<Character> { [] }
}
