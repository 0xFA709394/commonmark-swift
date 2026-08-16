#if !COCOAPODS
import CommonMark
#endif

/// 移植自 org.commonmark.ext.gfm.tables.internal.TableHtmlNodeRenderer
final class TableHtmlNodeRenderer: TableNodeRenderer {

    private let htmlWriter: HtmlWriter
    private let context: any HtmlNodeRendererContext

    init(_ context: any HtmlNodeRendererContext) {
        self.htmlWriter = context.writer
        self.context = context
    }

    override func renderBlock(_ tableBlock: TableBlock) {
        htmlWriter.line()
        htmlWriter.tag("table", getAttributes(tableBlock, "table"))
        renderChildren(tableBlock)
        htmlWriter.tag("/table")
        htmlWriter.line()
    }

    override func renderHead(_ tableHead: TableHead) {
        htmlWriter.line()
        htmlWriter.tag("thead", getAttributes(tableHead, "thead"))
        renderChildren(tableHead)
        htmlWriter.tag("/thead")
        htmlWriter.line()
    }

    override func renderBody(_ tableBody: TableBody) {
        htmlWriter.line()
        htmlWriter.tag("tbody", getAttributes(tableBody, "tbody"))
        renderChildren(tableBody)
        htmlWriter.tag("/tbody")
        htmlWriter.line()
    }

    override func renderRow(_ tableRow: TableRow) {
        htmlWriter.line()
        htmlWriter.tag("tr", getAttributes(tableRow, "tr"))
        renderChildren(tableRow)
        htmlWriter.tag("/tr")
        htmlWriter.line()
    }

    override func renderCell(_ tableCell: TableCell) {
        let tagName = tableCell.header ? "th" : "td"
        htmlWriter.line()
        htmlWriter.tag(tagName, getCellAttributes(tableCell, tagName))
        renderChildren(tableCell)
        htmlWriter.tag("/" + tagName)
        htmlWriter.line()
    }

    private func getAttributes(_ node: Node, _ tagName: String) -> OrderedMap {
        context.extendAttributes(node, tagName, OrderedMap())
    }

    private func getCellAttributes(_ tableCell: TableCell, _ tagName: String) -> OrderedMap {
        if let alignment = tableCell.alignment {
            let attrs = OrderedMap()
            attrs.put("align", TableHtmlNodeRenderer.getAlignValue(alignment))
            return context.extendAttributes(tableCell, tagName, attrs)
        } else {
            return context.extendAttributes(tableCell, tagName, OrderedMap())
        }
    }

    private static func getAlignValue(_ alignment: TableCell.Alignment) -> String {
        switch alignment {
        case .left:
            return "left"
        case .center:
            return "center"
        case .right:
            return "right"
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
