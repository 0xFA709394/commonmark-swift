/// What to do with a link/image processed by `LinkProcessor`.
///
/// 移植自 org.commonmark.parser.beta.LinkResult 与
/// org.commonmark.internal.inline.LinkResultImpl
/// (Java 的接口 + internal 实现合并为一个 final class;nil 表示 none)。
public final class LinkResult {

    enum LinkResultType {
        case wrap
        case replace
    }

    let type: LinkResultType
    let node: Node
    let position: Position

    private(set) var isIncludeMarker = false

    private init(_ type: LinkResultType, _ node: Node, _ position: Position) {
        self.type = type
        self.node = node
        self.position = position
    }

    /// If a `LinkInfo.marker` is present, include it in processing (i.e. treat it the same
    /// way as the brackets).
    @discardableResult
    public func includingMarker() -> LinkResult {
        isIncludeMarker = true
        return self
    }

    @available(*, deprecated, renamed: "includingMarker()")
    @discardableResult
    public func includeMarker() -> LinkResult {
        includingMarker()
    }

    /// Link not handled by processor.
    @available(*, deprecated, message: "return nil instead")
    public static func none() -> LinkResult? {
        nil
    }

    /// Wrap the link text in a node. This is the normal behavior for links, e.g. for this:
    ///
    ///     [my *text*](destination)
    ///
    /// The text is `my *text*`, a text node and emphasis. The text is wrapped in a `Link`
    /// node, which means the text is added as child nodes to it.
    ///
    /// - Parameters:
    ///   - node: the node to which the link text nodes will be added as child nodes
    ///   - position: the position to continue parsing from
    public static func wrapText(in node: Node, at position: Position) -> LinkResult {
        LinkResult(.wrap, node, position)
    }

    @available(*, deprecated, renamed: "wrapText(in:at:)")
    public static func wrapTextIn(_ node: Node, _ position: Position) -> LinkResult {
        wrapText(in: node, at: position)
    }

    /// Replace the link with a node. E.g. for this:
    ///
    ///     [^foo]
    ///
    /// The processor could decide to create a `FootnoteReference` node instead which replaces
    /// the link.
    ///
    /// - Parameters:
    ///   - node: the node to replace the link with
    ///   - position: the position to continue parsing from
    public static func replace(with node: Node, at position: Position) -> LinkResult {
        LinkResult(.replace, node, position)
    }

    @available(*, deprecated, renamed: "replace(with:at:)")
    public static func replaceWith(_ node: Node, _ position: Position) -> LinkResult {
        replace(with: node, at: position)
    }
}
