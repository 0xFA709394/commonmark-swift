/// Context that is passed to custom node renderers, see `MarkdownNodeRendererFactory.create`.
///
/// 移植自 org.commonmark.renderer.markdown.MarkdownNodeRendererContext
public protocol MarkdownNodeRendererContext {
    /// the writer to use
    var writer: MarkdownWriter { get }

    /// Render the specified node and its children using the configured renderers. This should be
    /// used to render child nodes; be careful not to pass the node that is being rendered, that
    /// would result in an endless loop.
    func render(_ node: Node)

    /// additional special characters that need to be escaped if they occur in normal text;
    /// currently only ASCII characters are allowed
    var specialCharacters: Set<Character> { get }
}
