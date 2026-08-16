#if !COCOAPODS
import CommonMark
#endif

/// 移植自 org.commonmark.ext.front.matter.YamlFrontMatterRawContent
public final class YamlFrontMatterRawContent: CustomNode {
    public var content: String

    public init(_ content: String) {
        self.content = content
    }
}
