#if !COCOAPODS
import CommonMark
#endif

/// 移植自 org.commonmark.ext.ins.internal.InsHtmlNodeRenderer
final class InsHtmlNodeRenderer: InsNodeRenderer {

    private let context: any HtmlNodeRendererContext
    private let html: HtmlWriter

    init(_ context: any HtmlNodeRendererContext) {
        self.context = context
        self.html = context.writer
    }

    override func render(_ node: Node) {
        let attributes = context.extendAttributes(node, "ins", OrderedMap())
        html.tag("ins", attributes)
        renderChildren(node)
        html.tag("/ins")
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
