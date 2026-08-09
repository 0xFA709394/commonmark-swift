/// A renderer for a set of node types.
///
/// 移植自 org.commonmark.renderer.NodeRenderer
public protocol NodeRenderer {
    /// the types of nodes that this renderer handles
    var nodeTypes: [Node.Type] { get }

    /// Render the specified node.
    ///
    /// - Parameter node: the node to render, will be an instance of one of `nodeTypes`
    func render(_ node: Node)

    /// Called before the root node is rendered, to do any initial processing at the start.
    func beforeRoot(_ rootNode: Node)

    /// Called after the root node is rendered, to do any final processing at the end.
    func afterRoot(_ rootNode: Node)
}

extension NodeRenderer {
    public func beforeRoot(_ rootNode: Node) {}
    public func afterRoot(_ rootNode: Node) {}
}
