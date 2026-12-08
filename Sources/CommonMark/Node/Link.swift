/// A link with a destination and an optional title; the link text is in child nodes.
///
/// Example for an inline link in a CommonMark document:
///
///     [link](/uri "title")
///
/// Note that the text in the link can contain inline formatting, so it could also contain an
/// `Image` or `Emphasis`, etc.
///
/// See [CommonMark Spec](https://spec.commonmark.org/0.31.2/#links)
open class Link: Node {

    public var destination: String?
    public var title: String?

    public override init() {}

    public init(_ destination: String?, _ title: String?) {
        self.destination = destination
        self.title = title
    }

    open override func accept(_ visitor: Visitor) {
        visitor.visit(self)
    }

    open override var descriptionAttributes: String {
        "destination=\(destination ?? "nil"), title=\(title ?? "nil")"
    }
}
