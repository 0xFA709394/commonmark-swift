#if !COCOAPODS
import CommonMark
#endif

/// 移植自 org.commonmark.ext.ins.internal.InsTextContentNodeRenderer
final class InsTextContentNodeRenderer: InsNodeRenderer {

    private let context: any TextContentNodeRendererContext

    init(_ context: any TextContentNodeRendererContext) {
        self.context = context
    }

    override func render(_ node: Node) {
        renderChildren(node)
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
