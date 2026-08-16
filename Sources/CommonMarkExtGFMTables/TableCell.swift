#if !COCOAPODS
import CommonMark
#endif

/// Table cell of a `TableRow` containing inline nodes.
///
/// 移植自 org.commonmark.ext.gfm.tables.TableCell
public final class TableCell: CustomNode {

    /// whether the cell is a header or not
    public var header = false

    /// the cell alignment or `nil` if no specific alignment
    public var alignment: Alignment?

    /// the cell width (the number of dash and colon characters in the delimiter row of the
    /// table for this column)
    public var width = 0

    /// How the cell is aligned horizontally.
    public enum Alignment {
        case left
        case center
        case right
    }
}
