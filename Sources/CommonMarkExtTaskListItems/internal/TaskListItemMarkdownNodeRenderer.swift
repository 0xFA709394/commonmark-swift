#if !COCOAPODS
import CommonMark
#endif

/// 移植自 org.commonmark.ext.task.list.items.internal.TaskListItemMarkdownNodeRenderer
final class TaskListItemMarkdownNodeRenderer: TaskListItemNodeRenderer {

    private let context: any MarkdownNodeRendererContext
    private let writer: MarkdownWriter

    init(_ context: any MarkdownNodeRendererContext) {
        self.context = context
        self.writer = context.writer
    }

    override func render(_ node: Node) {
        if let taskListItemNode = node as? TaskListItemMarker {
            let checkboxFill = taskListItemNode.checked ? "x" : " "
            writer.raw("[" + checkboxFill + "] ")
            renderChildren(node)
        }
    }

    private func renderChildren(_ parent: Node) {
        var node = parent.firstChild
        while let current = node {
            let next = current.next
            context.render(current)
            node = next
        }
    }
}
