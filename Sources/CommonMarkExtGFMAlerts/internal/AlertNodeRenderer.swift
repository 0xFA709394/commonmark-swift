#if !COCOAPODS
import CommonMark
#endif

/// 移植自 org.commonmark.ext.gfm.alerts.internal.AlertNodeRenderer(抽象基类)
class AlertNodeRenderer: NodeRenderer {

    var nodeTypes: [Node.Type] { [Alert.self] }

    func render(_ node: Node) {
        renderAlert(node as! Alert)
    }

    func renderAlert(_ alert: Alert) {
        preconditionFailure("renderAlert must be overridden by subclass")
    }

    /// Renders the children of a parent node, excluding `AlertTitle` nodes. `AlertTitle`
    /// is rendered separately from other content.
    final func renderChildren(_ parent: Node) {
        var node = parent.firstChild
        while let current = node {
            let next = current.next

            // AlertTitle is rendered separately from other nodes.
            if !(current is AlertTitle) {
                renderNode(current)
            }
            node = next
        }
    }

    /// Renders a single node. Subclasses must implement this to delegate to their context's
    /// render method.
    func renderNode(_ node: Node) {
        preconditionFailure("renderNode must be overridden by subclass")
    }
}
