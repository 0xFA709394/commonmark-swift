/// Factory for instantiating new node renderers when rendering is done.
///
/// 移植自 org.commonmark.renderer.text.TextContentNodeRendererFactory
public protocol TextContentNodeRendererFactory {
    /// Create a new node renderer for the specified rendering context.
    ///
    /// - Parameter context: the context for rendering (normally passed on to the node renderer)
    /// - Returns: a node renderer
    func create(_ context: TextContentNodeRendererContext) -> NodeRenderer
}
