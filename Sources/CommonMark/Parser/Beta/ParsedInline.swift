/// The result of a single inline parser. `nil` indicates that no inline was parsed.
///
/// 移植自 org.commonmark.parser.beta.ParsedInline 与
/// org.commonmark.internal.inline.ParsedInlineImpl
/// (Java 的接口 + internal 实现合并为一个 final class)。
public final class ParsedInline {

    let node: Node
    let position: Position

    public init(node: Node, position: Position) {
        self.node = node
        self.position = position
    }

    @available(*, deprecated, message: "return nil instead")
    public static func none() -> ParsedInline? {
        nil
    }

    @available(*, deprecated, renamed: "ParsedInline.init(node:position:)")
    public static func of(_ node: Node, _ position: Position) -> ParsedInline {
        ParsedInline(node: node, position: position)
    }
}
