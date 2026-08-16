#if !COCOAPODS
import CommonMark
#endif

/// 移植自 org.commonmark.ext.gfm.strikethrough.internal.StrikethroughMarkdownNodeRenderer
final class StrikethroughMarkdownNodeRenderer: StrikethroughNodeRenderer {

    private let context: any MarkdownNodeRendererContext
    private let writer: MarkdownWriter

    init(_ context: any MarkdownNodeRendererContext) {
        self.context = context
        self.writer = context.writer
    }

    override func render(_ node: Node) {
        let strikethrough = node as! Strikethrough
        writer.raw(strikethrough.openingDelimiter ?? "")
        renderChildren(node)
        writer.raw(strikethrough.closingDelimiter ?? "")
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
