#if !COCOAPODS
import CommonMark
#endif

/// 移植自 org.commonmark.ext.ins.internal.InsMarkdownNodeRenderer
final class InsMarkdownNodeRenderer: InsNodeRenderer {

    private let context: any MarkdownNodeRendererContext
    private let writer: MarkdownWriter

    init(_ context: any MarkdownNodeRendererContext) {
        self.context = context
        self.writer = context.writer
    }

    override func render(_ node: Node) {
        writer.raw("++")
        renderChildren(node)
        writer.raw("++")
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
