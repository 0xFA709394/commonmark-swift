#if !COCOAPODS
import CommonMark
#endif

/// 移植自 org.commonmark.ext.front.matter.parser.RawContentParser
public final class RawContentParser: FrontMatterParser {
    private var content = ""

    public init() {}

    public func onNextLine(_ block: YamlFrontMatterBlock, _ line: SourceLine) {
        content.append(line.content)
        content.append("\n")
    }

    public func onEndingSeparator(_ block: YamlFrontMatterBlock, _ separator: SourceLine) -> SeparatorRole {
        block.appendChild(YamlFrontMatterRawContent(content))
        return .blockEnd
    }

    public final class Factory: FrontMatterParserFactory {
        public init() {}
        public func create() -> any FrontMatterParser {
            RawContentParser()
        }
    }
}
