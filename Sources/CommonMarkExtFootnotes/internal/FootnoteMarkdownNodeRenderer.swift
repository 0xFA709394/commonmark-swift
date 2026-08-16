#if !COCOAPODS
import CommonMark
#endif

/// 移植自 org.commonmark.ext.footnotes.internal.FootnoteMarkdownNodeRenderer
final class FootnoteMarkdownNodeRenderer: NodeRenderer {

    private let writer: MarkdownWriter
    private let context: any MarkdownNodeRendererContext

    init(_ context: any MarkdownNodeRendererContext) {
        self.writer = context.writer
        self.context = context
    }

    var nodeTypes: [Node.Type] {
        [FootnoteReference.self, InlineFootnote.self, FootnoteDefinition.self]
    }

    func render(_ node: Node) {
        if let ref = node as? FootnoteReference {
            renderReference(ref)
        } else if let inlineFootnote = node as? InlineFootnote {
            renderInline(inlineFootnote)
        } else if let def = node as? FootnoteDefinition {
            renderDefinition(def)
        }
    }

    private func renderReference(_ ref: FootnoteReference) {
        writer.raw("[^")
        // The label is parsed as-is without escaping, so we can render it back as-is
        writer.raw(ref.label)
        writer.raw("]")
    }

    private func renderInline(_ inlineFootnote: InlineFootnote) {
        writer.raw("^[")
        renderChildren(inlineFootnote)
        writer.raw("]")
    }

    private func renderDefinition(_ def: FootnoteDefinition) {
        writer.raw("[^")
        writer.raw(def.label)
        writer.raw("]: ")

        writer.pushPrefix("    ")
        renderChildren(def)
        writer.popPrefix()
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
