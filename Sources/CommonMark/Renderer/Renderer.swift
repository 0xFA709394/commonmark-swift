/// 移植自 org.commonmark.renderer.Renderer
///
/// 偏差说明:Java 的 `render(Node, Appendable)` 不移植(Swift 无 Appendable;
/// 用 `render(_:) -> String`)。
public protocol Renderer {
    /// Render the tree of nodes to string.
    ///
    /// - Parameter node: the root node
    /// - Returns: the rendered string
    func render(_ node: Node) -> String
}
