/// Factory for instantiating new node renderers for rendering custom nodes.
///
/// 移植自 org.commonmark.renderer.markdown.MarkdownNodeRendererFactory
public protocol MarkdownNodeRendererFactory {
    /// Create a new node renderer for the specified rendering context.
    ///
    /// - Parameter context: the context for rendering (normally passed on to the node renderer)
    /// - Returns: a node renderer
    func create(_ context: MarkdownNodeRendererContext) -> NodeRenderer

    /// the additional special characters that this factory would like to have escaped in normal
    /// text; currently only ASCII characters are allowed
    var specialCharacters: Set<Character> { get }
}
