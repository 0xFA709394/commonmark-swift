/// Inline HTML element.
///
/// See [CommonMark Spec](https://spec.commonmark.org/0.31.2/#raw-html)
open class HtmlInline: Node {

    public var literal: String?

    open override func accept(_ visitor: Visitor) {
        visitor.visit(self)
    }
}
