/// Strong emphasis, e.g.:
///
///     Some **strong emphasis** or __strong emphasis__
///
/// See [CommonMark Spec: Emphasis and strong emphasis](https://spec.commonmark.org/0.31.2/#emphasis-and-strong-emphasis)
open class StrongEmphasis: Node, Delimited {

    public var delimiter: String?

    public override init() {}

    public init(_ delimiter: String?) {
        self.delimiter = delimiter
    }

    public var openingDelimiter: String? { delimiter }
    public var closingDelimiter: String? { delimiter }

    open override func accept(_ visitor: Visitor) {
        visitor.visit(self)
    }
}
