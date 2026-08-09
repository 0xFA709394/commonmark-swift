/// A thematic break, e.g. between text:
///
///     Some text
///
///     ___
///
///     Some other text.
///
/// See [CommonMark Spec](https://spec.commonmark.org/0.31.2/#thematic-breaks)
open class ThematicBreak: Block {

    /// the source literal that represents this node, if available
    public var literal: String?

    open override func accept(_ visitor: Visitor) {
        visitor.visit(self)
    }
}
