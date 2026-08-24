/// Extension point for adding/changing attributes on HTML tags for a node.
///
/// 移植自 org.commonmark.renderer.html.AttributeProvider
public protocol AttributeProvider {
    /// Set the attributes for a HTML tag of the specified node by modifying the provided map.
    ///
    /// This allows to change or even remove default attributes. With great power comes great
    /// responsibility.
    ///
    /// The attribute keys and values will be fully HTML-escaped on output, so don't
    /// escape them here, otherwise they will be double-escaped.
    /// (注意:与 Java 原版注释不同,本实现不会"保留字符实体"——值中的 `&amp;` 会被
    /// 转义为 `&amp;amp;`,请始终传入未转义的原文。)
    ///
    /// This method may be called multiple times for the same node, if the node is rendered using
    /// multiple nested tags (e.g. code blocks).
    ///
    /// - Parameters:
    ///   - node: the node to set attributes for
    ///   - tagName: the HTML tag name that these attributes are for (e.g. `h1`, `pre`, `code`)
    ///   - attributes: the attributes, with any default attributes already set in the map
    func setAttributes(_ node: Node, _ tagName: String, _ attributes: OrderedMap)
}
