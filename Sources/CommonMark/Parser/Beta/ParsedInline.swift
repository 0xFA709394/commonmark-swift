/// The result of a single inline parser. Use the static methods to create instances.
///
/// 移植自 org.commonmark.parser.beta.ParsedInline 与
/// org.commonmark.internal.inline.ParsedInlineImpl
/// (Java 的接口 + internal 实现合并为一个 final class;nil 表示 none)。
/// 本类型不应由客户端构造(只能通过 `of` 工厂)。
public final class ParsedInline {

    let node: Node
    let position: Position

    private init(_ node: Node, _ position: Position) {
        self.node = node
        self.position = position
    }

    public static func none() -> ParsedInline? {
        nil
    }

    public static func of(_ node: Node, _ position: Position) -> ParsedInline {
        ParsedInline(node, position)
    }
}
