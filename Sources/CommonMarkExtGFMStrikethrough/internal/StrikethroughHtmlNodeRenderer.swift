#if !COCOAPODS
import CommonMark
#endif

/// 移植自 org.commonmark.ext.gfm.strikethrough.internal.StrikethroughHtmlNodeRenderer
final class StrikethroughHtmlNodeRenderer: StrikethroughNodeRenderer {

    private let context: any HtmlNodeRendererContext
    private let html: HtmlWriter

    init(_ context: any HtmlNodeRendererContext) {
        self.context = context
        self.html = context.writer
    }

    override func render(_ node: Node) {
        let attributes = context.extendAttributes(node, "del", OrderedMap())
        html.tag("del", attributes)
        renderChildren(node)
        html.tag("/del")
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
