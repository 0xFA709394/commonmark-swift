#if !COCOAPODS
import CommonMark
#endif

/// 移植自 org.commonmark.ext.front.matter.YamlFrontMatterVisitor
///
/// 偏差说明:Java 的 `Map<String, List<String>>`(LinkedHashMap)对应 Swift
/// `[String: [String]]` + `dataKeys`(插入序)。
public final class YamlFrontMatterVisitor: AbstractVisitor {
    private var present = false
    private var valuesByKey: [String: [String]] = [:]
    private var dataKeyOrder: [String] = []
    private var content = ""

    public override init() {}

    /// Reads the YAML front matter metadata, if the Markdown document has the front matter and
    /// the extension uses `YamlSubsetParser` (default).
    ///
    /// - Returns: The data stored in YAML front matter or empty map.
    public static func readData(_ document: Node) -> [String: [String]] {
        let visitor = YamlFrontMatterVisitor()
        document.accept(visitor)
        return visitor.data
    }

    /// Reads the raw content of the front matter, if the Markdown document has the front matter
    /// and the extension uses `RawContentParser`.
    ///
    /// - Returns: Raw content of the front matter as string or empty string.
    public static func readRawContent(_ document: Node) -> String {
        let visitor = YamlFrontMatterVisitor()
        document.accept(visitor)
        return visitor.rawContent
    }

    public override func visit(_ customNode: CustomNode) {
        if let node = customNode as? YamlFrontMatterNode {
            if valuesByKey[node.key] == nil {
                dataKeyOrder.append(node.key)
            }
            valuesByKey[node.key] = node.values
            present = true
        } else if let rawContent = customNode as? YamlFrontMatterRawContent {
            content = rawContent.content
            present = true
        } else {
            super.visit(customNode)
        }
    }

    /// The YAML front matter metadata, if the Markdown document has the front matter and the
    /// extension uses `YamlSubsetParser` (default).
    public var data: [String: [String]] {
        valuesByKey
    }

    @available(*, deprecated, renamed: "data")
    public func getData() -> [String: [String]] {
        data
    }

    /// 插入序的 key 列表(对应 Java LinkedHashMap 的 keySet 迭代序)
    public var dataKeys: [String] {
        dataKeyOrder
    }

    @available(*, deprecated, renamed: "dataKeys")
    public func getDataKeys() -> [String] {
        dataKeys
    }

    /// The raw content of the front matter, if the Markdown document has the front matter and
    /// the extension uses `RawContentParser`.
    public var rawContent: String {
        content
    }

    @available(*, deprecated, renamed: "rawContent")
    public func getRawContent() -> String {
        rawContent
    }

    public var isFrontMatterPresent: Bool {
        present
    }
}
