/// Renders nodes to plain text content with minimal markup-like additions.
///
/// Create a renderer with `TextContentRenderer()` or configure it with a ``Configuration``
/// value. Example:
///
///     let renderer = TextContentRenderer { configuration in
///         configuration.lineBreakRendering = .strip
///     }
///     renderer.render(node)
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
    @available(*, deprecated, message: "use TextContentRenderer(configuration:)")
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
    ///
    /// 保留为 `TextContentRendererExtension.extend(rendererBuilder:)` 协议的配置载体以及
    /// `TextContentRenderer` 的内部构造引擎;其公开配置方法已全部 deprecated(仅遗留的
    /// `stripNewlines` 保持其原有的 legacy deprecation 不变)——直接配置请改用
    /// ``TextContentRenderer/Configuration`` + `TextContentRenderer(configuration:)`。
    ///
    /// 注意:类本身不标 deprecated。`TextContentRendererExtension` 协议签名仍引用本类
    /// 型,而 Swift 无法在用例处抑制 deprecation warning;标在类上会让协议声明与所有
    /// 扩展模块的 `extend` 实现产生不可消除的警告。
    public final class Builder {

        var nodeRendererFactories: [any TextContentNodeRendererFactory] = []
        var lineBreakRendering = LineBreakRendering.compact

        /// - Returns: the configured `TextContentRenderer`
        @available(*, deprecated, message: "use TextContentRenderer(configuration:)")
        public func build() -> TextContentRenderer {
            TextContentRenderer(self)
        }

        /// Configure how line breaks (newlines) are rendered, see `LineBreakRendering`. The
        /// default is `.compact`.
        @available(*, deprecated, message: "use TextContentRenderer(configuration:)")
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
        @available(*, deprecated, message: "use TextContentRenderer(configuration:)")
        @discardableResult
        public func nodeRendererFactory(_ nodeRendererFactory: any TextContentNodeRendererFactory) -> Builder {
            _appendNodeRendererFactory(nodeRendererFactory)
            return self
        }

        /// - Parameter extensions: extensions to use on this text content renderer
        @available(*, deprecated, message: "use TextContentRenderer(configuration:)")
        @discardableResult
        public func extensions(_ extensions: [any Extension]) -> Builder {
            _applyExtensions(extensions)
            return self
        }

        /// 内部实现:应用扩展(各 `TextContentRendererExtension` 的 extend 副作用向
        /// builder 注册 node renderer 工厂)。
        func _applyExtensions(_ extensions: [any Extension]) {
            for ext in extensions {
                if let textContentRendererExtension = ext as? any TextContentRendererExtension {
                    textContentRendererExtension.extend(rendererBuilder: self)
                }
            }
        }

        // MARK: - 框架内部追加方法

        // 供 `TextContentRendererExtension.extend(rendererBuilder:)` 实现调用——包括本仓
        // 库各扩展模块与第三方扩展作者(扩展位于独立 Swift 模块,internal 不可见,故为
        // public 下划线命名;对应的 public 链式方法已 deprecated)。非扩展实现场景请勿
        // 使用:配置渲染器请用 ``TextContentRenderer/Configuration`` +
        // `TextContentRenderer(configuration:)`。

        public func _appendNodeRendererFactory(_ nodeRendererFactory: any TextContentNodeRendererFactory) {
            nodeRendererFactories.append(nodeRendererFactory)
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

extension TextContentRenderer {
    /// 纯文本渲染器配置(值类型)。组装后传入 `TextContentRenderer(configuration:)`。
    ///
    /// 注意:`extensions` 最先应用(其 extend 副作用注册 node renderer 工厂),然后才
    /// 追加 `nodeRendererFactories` 数组——即扩展注册的组件排在显式注册之前。
    public struct Configuration {
        public var extensions: [any Extension] = []
        public var lineBreakRendering = LineBreakRendering.compact
        public var nodeRendererFactories: [any TextContentNodeRendererFactory] = []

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
        builder.lineBreakRendering = configuration.lineBreakRendering
        // 扩展先应用(副作用注册工厂),与 Builder 链式中 extensions 在前的用法一致
        builder._applyExtensions(configuration.extensions)
        // 显式注册排在扩展之后
        configuration.nodeRendererFactories.forEach { builder._appendNodeRendererFactory($0) }
        self.init(builder)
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
