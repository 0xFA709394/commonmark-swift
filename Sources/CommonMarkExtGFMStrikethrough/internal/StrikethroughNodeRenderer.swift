#if !COCOAPODS
import CommonMark
#endif

/// 移植自 org.commonmark.ext.gfm.strikethrough.internal.StrikethroughNodeRenderer(抽象基类)
class StrikethroughNodeRenderer: NodeRenderer {
    var nodeTypes: [Node.Type] { [Strikethrough.self] }

    func render(_ node: Node) {
        preconditionFailure("render must be overridden by subclass")
    }
}
