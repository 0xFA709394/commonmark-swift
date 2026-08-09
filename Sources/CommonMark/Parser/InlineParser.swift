/// Parser for inline content (text, links, emphasized text, etc).
///
/// 移植自 org.commonmark.parser.InlineParser
public protocol InlineParser {
    /// - Parameters:
    ///   - lines: the source content to parse as inline
    ///   - node: the node to append resulting nodes to (as children)
    func parse(_ lines: SourceLines, _ node: Node)
}
