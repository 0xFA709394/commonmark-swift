#if !COCOAPODS
import CommonMark
#endif

/// 移植自 org.commonmark.ext.front.matter.YamlFrontMatterNode
public final class YamlFrontMatterNode: CustomNode {
    public var key: String
    public var values: [String]

    public init(_ key: String, _ values: [String]) {
        self.key = key
        self.values = values
    }
}
