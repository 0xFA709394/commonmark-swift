#if !COCOAPODS
import CommonMark
#endif

/// 移植自 org.commonmark.ext.front.matter.internal.YamlFrontMatterNodeRenderer(抽象基类)
class YamlFrontMatterNodeRenderer: NodeRenderer {
    var nodeTypes: [Node.Type] { [YamlFrontMatterBlock.self] }

    func render(_ node: Node) {
        preconditionFailure("render must be overridden by subclass")
    }
}
