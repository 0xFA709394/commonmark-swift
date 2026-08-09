/// A block quote, e.g.:
///
///     > Some quoted text
///
/// Note that child nodes are themselves blocks, e.g. `Paragraph`, `ListBlock` etc.
///
/// See [CommonMark Spec](https://spec.commonmark.org/0.31.2/#block-quotes)
open class BlockQuote: Block {
    open override func accept(_ visitor: Visitor) {
        visitor.visit(self)
    }
}
