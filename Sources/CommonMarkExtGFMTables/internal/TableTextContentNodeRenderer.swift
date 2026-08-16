#if !COCOAPODS
import CommonMark
#endif

/// The Table node renderer that is needed for rendering GFM tables (GitHub Flavored Markdown) to
/// text content.
///
/// 移植自 org.commonmark.ext.gfm.tables.internal.TableTextContentNodeRenderer
final class TableTextContentNodeRenderer: TableNodeRenderer {

    private let textContentWriter: TextContentWriter
    private let context: any TextContentNodeRendererContext

    init(_ context: any TextContentNodeRendererContext) {
        self.textContentWriter = context.writer
        self.context = context
    }

    override func renderBlock(_ tableBlock: TableBlock) {
        // Render rows tight
        textContentWriter.pushTight(true)
        renderChildren(tableBlock)
        textContentWriter.popTight()
        textContentWriter.block()
    }

    override func renderHead(_ tableHead: TableHead) {
        renderChildren(tableHead)
    }

    override func renderBody(_ tableBody: TableBody) {
        renderChildren(tableBody)
    }

    override func renderRow(_ tableRow: TableRow) {
        renderChildren(tableRow)
        textContentWriter.block()
    }

    override func renderCell(_ tableCell: TableCell) {
        renderChildren(tableCell)
        // For the last cell in row, don't render the delimiter
        if tableCell.next != nil {
            textContentWriter.write("|")
            textContentWriter.whitespace()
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
