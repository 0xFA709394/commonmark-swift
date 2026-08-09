/// A child of a `ListBlock`, containing other blocks (e.g. `Paragraph`, other lists, etc).
///
/// Note that a list item can't directly contain `Text`, it needs to be:
/// `ListItem` : `Paragraph` : `Text`. If you want a list that is rendered tightly, create a list
/// with `ListBlock.tight`.
///
/// See [CommonMark Spec: List items](https://spec.commonmark.org/0.31.2/#list-items)
open class ListItem: Block {

    /// The indent of the marker such as "-" or "1." in columns (spaces or tab stop of 4) if
    /// available, or nil otherwise.
    public var markerIndent: Int?

    /// The indent of the content in columns (spaces or tab stop of 4) if available, or nil
    /// otherwise. The content indent is counted from the beginning of the line and includes the
    /// marker on the first line.
    public var contentIndent: Int?

    open override func accept(_ visitor: Visitor) {
        visitor.visit(self)
    }
}
