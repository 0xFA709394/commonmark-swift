#if !COCOAPODS
import CommonMark
#endif

/// 移植自 org.commonmark.ext.gfm.strikethrough.internal.StrikethroughTextContentNodeRenderer
final class StrikethroughTextContentNodeRenderer: StrikethroughNodeRenderer {

    private let context: any TextContentNodeRendererContext
    private let textContent: TextContentWriter

    init(_ context: any TextContentNodeRendererContext) {
        self.context = context
        self.textContent = context.writer
    }

    override func render(_ node: Node) {
        textContent.write("/")
        renderChildren(node)
        textContent.write("/")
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
