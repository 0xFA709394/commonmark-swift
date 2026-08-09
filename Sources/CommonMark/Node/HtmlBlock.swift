/// HTML block
///
/// See [CommonMark Spec](https://spec.commonmark.org/0.31.2/#html-blocks)
open class HtmlBlock: Block {

    public var literal: String?

    open override func accept(_ visitor: Visitor) {
        visitor.visit(self)
    }
}
