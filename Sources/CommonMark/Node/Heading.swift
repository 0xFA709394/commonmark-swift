/// A heading, e.g.:
///
///     First heading
///     =============
///
///     ## Another heading
///
/// See [CommonMark Spec: ATX headings](https://spec.commonmark.org/0.31.2/#atx-headings),
/// [Setext headings](https://spec.commonmark.org/0.31.2/#setext-headings)
open class Heading: Block {

    public var level = 0

    open override func accept(_ visitor: Visitor) {
        visitor.visit(self)
    }
}
