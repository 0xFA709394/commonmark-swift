/// Inline code span, e.g.:
///
///     Some `inline code`
///
/// See [CommonMark Spec](https://spec.commonmark.org/0.31.2/#code-spans)
open class Code: Node {

    /// the literal text in the code span (note that it's not necessarily the raw text
    /// between backticks, e.g. when spaces are stripped)
    public var literal: String?

    public override init() {}

    public init(_ literal: String?) {
        self.literal = literal
    }

    open override func accept(_ visitor: Visitor) {
        visitor.visit(self)
    }
}
