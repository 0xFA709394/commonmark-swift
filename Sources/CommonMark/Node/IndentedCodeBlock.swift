/// An indented code block, e.g.:
///
///     Code follows:
///
///         foo
///         bar
///
/// See [CommonMark Spec](https://spec.commonmark.org/0.31.2/#indented-code-blocks)
open class IndentedCodeBlock: Block {

    public var literal: String?

    open override func accept(_ visitor: Visitor) {
        visitor.visit(self)
    }
}
