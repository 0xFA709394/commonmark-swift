/// A bullet list, e.g.:
///
///     - One
///     - Two
///     - Three
///
/// The children are `ListItem` blocks, which contain other blocks (or nested lists).
///
/// See [CommonMark Spec: List items](https://spec.commonmark.org/0.31.2/#list-items)
open class BulletList: ListBlock {

    /// the bullet list marker that was used, e.g. `-`, `*` or `+`, if available, or nil otherwise
    public var marker: String?

    open override func accept(_ visitor: Visitor) {
        visitor.visit(self)
    }
}
