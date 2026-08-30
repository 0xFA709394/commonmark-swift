/// Renders nodes to Markdown (CommonMark syntax).
///
/// Create a renderer with `MarkdownRenderer()` or configure it with a ``Configuration`` value.
/// Example:
///
///     let renderer = MarkdownRenderer { configuration in
///         configuration.lineSeparator = "\r\n"
///     }
///     renderer.render(node)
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
    @available(*, deprecated, message: "use MarkdownRenderer(configuration:)")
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
    ///
    /// 保留为 `MarkdownRendererExtension.extend(rendererBuilder:)` 协议的配置载体以及
    /// `MarkdownRenderer` 的内部构造引擎;其公开配置方法已全部 deprecated——直接配置请
    /// 改用 ``MarkdownRenderer/Configuration`` + `MarkdownRenderer(configuration:)`。
    ///
    /// 注意:类本身不标 deprecated。`MarkdownRendererExtension` 协议签名仍引用本类型,
    /// 而 Swift 无法在用例处抑制 deprecation warning;标在类上会让协议声明与所有扩展
    /// 模块的 `extend` 实现产生不可消除的警告。
    public final class Builder {

        var lineSeparator = "\n"
        var nodeRendererFactories: [any MarkdownNodeRendererFactory] = []

        /// - Returns: the configured `MarkdownRenderer`
        @available(*, deprecated, message: "use MarkdownRenderer(configuration:)")
        public func build() -> MarkdownRenderer {
            MarkdownRenderer(self)
        }

        /// Set the line separator (line terminator) that the writer should use. The default is
        /// a newline (`\n`) on all systems.
        @available(*, deprecated, message: "use MarkdownRenderer(configuration:)")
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
        @available(*, deprecated, message: "use MarkdownRenderer(configuration:)")
        @discardableResult
        public func nodeRendererFactory(_ nodeRendererFactory: any MarkdownNodeRendererFactory) -> Builder {
            _appendNodeRendererFactory(nodeRendererFactory)
            return self
        }

        /// - Parameter extensions: extensions to use on this renderer
        @available(*, deprecated, message: "use MarkdownRenderer(configuration:)")
        @discardableResult
        public func extensions(_ extensions: [any Extension]) -> Builder {
            _applyExtensions(extensions)
            return self
        }

        /// 内部实现:应用扩展(各 `MarkdownRendererExtension` 的 extend 副作用向 builder
        /// 注册 node renderer 工厂)。
        func _applyExtensions(_ extensions: [any Extension]) {
            for ext in extensions {
                if let markdownRendererExtension = ext as? any MarkdownRendererExtension {
                    markdownRendererExtension.extend(rendererBuilder: self)
                }
            }
        }

        // MARK: - 框架内部追加方法

        // 供 `MarkdownRendererExtension.extend(rendererBuilder:)` 实现调用——包括本仓库
        // 各扩展模块与第三方扩展作者(扩展位于独立 Swift 模块,internal 不可见,故为
        // public 下划线命名;对应的 public 链式方法已 deprecated)。非扩展实现场景请
        // 勿使用:配置渲染器请用 ``MarkdownRenderer/Configuration`` +
        // `MarkdownRenderer(configuration:)`。

        public func _appendNodeRendererFactory(_ nodeRendererFactory: any MarkdownNodeRendererFactory) {
            nodeRendererFactories.append(nodeRendererFactory)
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

extension MarkdownRenderer {
    /// Markdown 渲染器配置(值类型)。组装后传入 `MarkdownRenderer(configuration:)`。
    ///
    /// 注意:`extensions` 最先应用(其 extend 副作用注册 node renderer 工厂),然后才
    /// 追加 `nodeRendererFactories` 数组——即扩展注册的组件排在显式注册之前。
    public struct Configuration {
        public var extensions: [any Extension] = []
        public var lineSeparator = "\n"
        public var nodeRendererFactories: [any MarkdownNodeRendererFactory] = []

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
        builder.lineSeparator = configuration.lineSeparator
        // 扩展先应用(副作用注册工厂),与 Builder 链式中 extensions 在前的用法一致
        builder._applyExtensions(configuration.extensions)
        // 显式注册排在扩展之后
        configuration.nodeRendererFactories.forEach { builder._appendNodeRendererFactory($0) }
        self.init(builder)
    }
}

/// Extension for `MarkdownRenderer` for rendering custom nodes.
///
/// 移植自 org.commonmark.renderer.markdown.MarkdownRenderer.MarkdownRendererExtension
public protocol MarkdownRendererExtension: Extension {
    /// Extend Markdown rendering, usually by registering custom node renderers using
    /// `Builder._appendNodeRendererFactory`.
    func extend(rendererBuilder: MarkdownRenderer.Builder)
}

/// Java 匿名 MarkdownNodeRendererFactory(CoreMarkdownNodeRenderer::new)
private struct CoreMarkdownNodeRendererFactory: MarkdownNodeRendererFactory {
    func create(_ context: MarkdownNodeRendererContext) -> NodeRenderer {
        CoreMarkdownNodeRenderer(context)
    }

    var specialCharacters: Set<Character> { [] }
}
