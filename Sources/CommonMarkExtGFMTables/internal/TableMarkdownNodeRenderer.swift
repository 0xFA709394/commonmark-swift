#if !COCOAPODS
import CommonMark
#endif

/// The Table node renderer that is needed for rendering GFM tables (GitHub Flavored Markdown) to
/// markdown text.
///
/// 移植自 org.commonmark.ext.gfm.tables.internal.TableMarkdownNodeRenderer
final class TableMarkdownNodeRenderer: TableNodeRenderer {
    private let writer: MarkdownWriter
    private let context: any MarkdownNodeRendererContext

    private let pipe = AsciiMatcher.builder().c("|").build()

    private var columns: [TableCell.Alignment?] = []

    init(_ context: any MarkdownNodeRendererContext) {
        self.writer = context.writer
        self.context = context
    }

    override func renderBlock(_ node: TableBlock) {
        columns.removeAll()
        writer.pushTight(true)
        renderChildren(node)
        writer.popTight()
        writer.block()
    }

    override func renderHead(_ node: TableHead) {
        renderChildren(node)
        for columnAlignment in columns {
            writer.raw("|")
            if columnAlignment == .left {
                writer.raw(":---")
            } else if columnAlignment == .right {
                writer.raw("---:")
            } else if columnAlignment == .center {
                writer.raw(":---:")
            } else {
                writer.raw("---")
            }
        }
        writer.raw("|")
        writer.block()
    }

    override func renderBody(_ node: TableBody) {
        renderChildren(node)
    }

    override func renderRow(_ node: TableRow) {
        renderChildren(node)
        // Trailing | at the end of the line
        writer.raw("|")
        writer.block()
    }

    override func renderCell(_ node: TableCell) {
        if node.parent != nil && node.parent!.parent is TableHead {
            columns.append(node.alignment)
        }
        writer.raw("|")
        writer.pushRawEscape(pipe)
        renderChildren(node)
        writer.popRawEscape()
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
