/// 移植自 org.commonmark.renderer.text.TextContentNodeRendererContext
public protocol TextContentNodeRendererContext {
    /// Controls how line breaks should be rendered, see `LineBreakRendering`.
    var lineBreakRendering: LineBreakRendering { get }

    /// true for stripping new lines and render text as "single line", false for keeping all
    /// line breaks.
    @available(*, deprecated, message: "use lineBreakRendering instead")
    var stripNewlines: Bool { get }

    /// the writer to use
    var writer: TextContentWriter { get }

    /// Render the specified node and its children using the configured renderers. This should be
    /// used to render child nodes; be careful not to pass the node that is being rendered, that
    /// would result in an endless loop.
    func render(_ node: Node)
}
