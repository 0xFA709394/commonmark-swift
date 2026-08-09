/// An ordered list, e.g.:
///
///     1. One
///     2. Two
///     3. Three
///
/// The children are `ListItem` blocks, which contain other blocks (or nested lists).
///
/// See [CommonMark Spec: List items](https://spec.commonmark.org/0.31.2/#list-items)
open class OrderedList: ListBlock {

    /// the delimiter used in the marker, e.g. `.` or `)`, if available, or nil otherwise
    public var markerDelimiter: String?

    /// the start number used in the marker, e.g. `1`, if available, or nil otherwise
    public var markerStartNumber: Int?

    open override func accept(_ visitor: Visitor) {
        visitor.visit(self)
    }
}
