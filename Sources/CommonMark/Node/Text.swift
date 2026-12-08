/// A text node, e.g. in:
///
///     foo *bar*
///
/// The `foo ` is a text node, and the `bar` inside the emphasis is also a text node.
///
/// See [CommonMark Spec](https://spec.commonmark.org/0.31.2/#textual-content)
open class Text: Node {

    public var literal: String?

    public override init() {}

    public init(_ literal: String?) {
        self.literal = literal
    }

    open override func accept(_ visitor: Visitor) {
        visitor.visit(self)
    }

    open override var descriptionAttributes: String {
        "literal=\(literal ?? "nil")"
    }
}
