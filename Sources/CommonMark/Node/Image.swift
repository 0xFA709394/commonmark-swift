/// An image, e.g.:
///
///     ![foo](/url "title")
///
/// See [CommonMark Spec](https://spec.commonmark.org/0.31.2/#images)
open class Image: Node {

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
