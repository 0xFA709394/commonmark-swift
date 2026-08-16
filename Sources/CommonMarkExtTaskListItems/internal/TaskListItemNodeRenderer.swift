#if !COCOAPODS
import CommonMark
#endif

/// 移植自 org.commonmark.ext.task.list.items.internal.TaskListItemNodeRenderer(抽象基类)
class TaskListItemNodeRenderer: NodeRenderer {
    var nodeTypes: [Node.Type] { [TaskListItemMarker.self] }

    func render(_ node: Node) {
        preconditionFailure("render must be overridden by subclass")
    }
}
