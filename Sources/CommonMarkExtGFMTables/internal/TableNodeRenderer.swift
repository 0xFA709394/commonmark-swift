#if !COCOAPODS
import CommonMark
#endif

/// 移植自 org.commonmark.ext.gfm.tables.internal.TableNodeRenderer(抽象基类)
class TableNodeRenderer: NodeRenderer {

    var nodeTypes: [Node.Type] {
        [TableBlock.self, TableHead.self, TableBody.self, TableRow.self, TableCell.self]
    }

    func render(_ node: Node) {
        if let tableBlock = node as? TableBlock {
            renderBlock(tableBlock)
        } else if let tableHead = node as? TableHead {
            renderHead(tableHead)
        } else if let tableBody = node as? TableBody {
            renderBody(tableBody)
        } else if let tableRow = node as? TableRow {
            renderRow(tableRow)
        } else if let tableCell = node as? TableCell {
            renderCell(tableCell)
        }
    }

    func renderBlock(_ node: TableBlock) {
        preconditionFailure("renderBlock must be overridden by subclass")
    }

    func renderHead(_ node: TableHead) {
        preconditionFailure("renderHead must be overridden by subclass")
    }

    func renderBody(_ node: TableBody) {
        preconditionFailure("renderBody must be overridden by subclass")
    }

    func renderRow(_ node: TableRow) {
        preconditionFailure("renderRow must be overridden by subclass")
    }

    func renderCell(_ node: TableCell) {
        preconditionFailure("renderCell must be overridden by subclass")
    }
}
