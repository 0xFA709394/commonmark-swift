#if !COCOAPODS
import CommonMark
#endif

/// 移植自 org.commonmark.ext.image.attributes.internal.ImageAttributesDelimiterProcessor
final class ImageAttributesDelimiterProcessor: DelimiterProcessor {

    // Only allow a defined set of attributes to be used.
    private static let supportedAttributes: Set<String> = ["width", "height"]

    var openingCharacter: Character { "{" }

    var closingCharacter: Character { "}" }

    var minLength: Int { 1 }

    func process(_ openingRun: DelimiterRun, _ closingRun: DelimiterRun) -> Int {
        if openingRun.length != 1 {
            return 0
        }

        // Check if the attributes can be applied - if the previous node is an Image, and if all
        // the attributes are in the set of SUPPORTED_ATTRIBUTES
        let opener = openingRun.opener
        guard let nodeToStyle = opener.previous, nodeToStyle is Image else {
            return 0
        }

        var toUnlink: [Node] = []
        var content = ""

        for node in Nodes.between(opener, closingRun.closer) {
            // Only Text nodes can be used for attributes
            if let text = node as? Text {
                content.append(text.literal ?? "")
                toUnlink.append(node)
            } else {
                // This node type is not supported, so stop here (no need to check any further
                // ones).
                return 0
            }
        }

        let attributesMap = OrderedMap()
        for s in ImageAttributesDelimiterProcessor.javaSplitWhitespace(content) {
            let attribute = ImageAttributesDelimiterProcessor.javaSplit(s, "=")
            if attribute.count > 1
                && ImageAttributesDelimiterProcessor.supportedAttributes.contains(
                    attribute[0].lowercased())
            {
                attributesMap.put(attribute[0], attribute[1])
            } else {
                // This attribute is not supported, so stop here (no need to check any further
                // ones).
                return 0
            }
        }

        // Unlink the tmp nodes
        for node in toUnlink {
            node.unlink()
        }

        if !attributesMap.isEmpty {
            let imageAttributes = ImageAttributes(attributesMap)

            // The new node is added as a child of the image node to which the attributes apply.
            nodeToStyle.appendChild(imageAttributes)
        }

        return 1
    }

    /// Java `attributes.split("\\s+")`(limit=0:移除尾部空串;连续空白为单个分隔符;
    /// Java \s 为 ASCII 空白;无匹配时返回包含原串的单元素数组——空串也不例外)
    static func javaSplitWhitespace(_ s: String) -> [String] {
        // Java: `"".split("\\s+")` == [""];缺了这一条,`![x](/u){}` 的花括号会被静默吞掉
        if s.isEmpty { return [""] }
        let seps: Set<Character> = [" ", "\t", "\n", "\u{B}", "\u{C}", "\r"]
        var parts: [String] = []
        var current = ""
        var inRun = false
        for c in s {
            if seps.contains(c) {
                if !inRun {
                    parts.append(current)
                    current = ""
                    inRun = true
                }
            } else {
                current.append(c)
                inRun = false
            }
        }
        parts.append(current)
        while parts.last == "" {
            parts.removeLast()
        }
        return parts
    }

    /// Java `s.split("=")`(limit=0:移除尾部空串)
    static func javaSplit(_ s: String, _ separator: Character) -> [String] {
        var parts = s.split(separator: separator, omittingEmptySubsequences: false).map(String.init)
        while parts.last == "" {
            parts.removeLast()
        }
        return parts
    }
}
