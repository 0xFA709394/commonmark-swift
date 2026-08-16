#if !COCOAPODS
import CommonMark
#endif

/// 移植自 org.commonmark.ext.ins.internal.InsNodeRenderer(抽象基类)
class InsNodeRenderer: NodeRenderer {
    var nodeTypes: [Node.Type] { [Ins.self] }

    func render(_ node: Node) {
        preconditionFailure("render must be overridden by subclass")
    }
}
