/// A link reference definition, e.g.:
///
///     [foo]: /url "title"
///
/// They can be referenced anywhere else in the document to produce a link using `[foo]`.
/// The definitions themselves are usually not rendered in the final output.
///
/// See [CommonMark Spec](https://spec.commonmark.org/0.31.2/#link-reference-definition)
open class LinkReferenceDefinition: Block {

    public var label: String?
    public var destination: String?
    public var title: String?

    public override init() {}

    public init(_ label: String?, _ destination: String?, _ title: String?) {
        self.label = label
        self.destination = destination
        self.title = title
    }

    open override func accept(_ visitor: Visitor) {
        visitor.visit(self)
    }
}
