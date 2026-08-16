#if !COCOAPODS
import CommonMark
#endif

/// 移植自 org.commonmark.ext.task.list.items.internal.TaskListItemHtmlNodeRenderer
final class TaskListItemHtmlNodeRenderer: TaskListItemNodeRenderer {

    private let context: any HtmlNodeRendererContext
    private let html: HtmlWriter

    init(_ context: any HtmlNodeRendererContext) {
        self.context = context
        self.html = context.writer
    }

    override func render(_ node: Node) {
        if let marker = node as? TaskListItemMarker {
            let attributes = OrderedMap()
            attributes.put("type", "checkbox")
            attributes.put("disabled", "")
            if marker.checked {
                attributes.put("checked", "")
            }
            html.tag("input", context.extendAttributes(node, "input", attributes))
            // Add a space after the input tag (as the next text node has been trimmed)
            html.text(" ")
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
