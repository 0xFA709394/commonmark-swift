#if !COCOAPODS
import CommonMark
#endif

/// Parses the content of the front matter block between `---` separators. The implementations
/// should add at least 1 child node to `YamlFrontMatterBlock` to store the result of the parsing.
///
/// 移植自 org.commonmark.ext.front.matter.parser.FrontMatterParser
public protocol FrontMatterParser {
    func onNextLine(_ block: YamlFrontMatterBlock, _ line: SourceLine)

    /// Notifies about finding the line with the ending separator (`---` or `...`, without
    /// initial whitespace). Advanced parsers may be able to determine that the separator is a
    /// part of the single-/double-quoted multiline string and return `.content` to include it
    /// in the front matter content. In this case, front matter parsing continues until finding
    /// another separator. To end the parsing, return `.blockEnd`.
    ///
    /// - Parameters:
    ///   - block: Main block node
    ///   - separator: `---` or `...`
    /// - Returns: Separator role: block end or the part of the front matter content
    func onEndingSeparator(_ block: YamlFrontMatterBlock, _ separator: SourceLine) -> SeparatorRole

    /// Notifies that the front matter block was closed, either by an ending separator or by
    /// the end of the document (unclosed front matter). Implementations should flush any
    /// pending state into `block`. Called after `onEndingSeparator` for closed blocks.
    func onBlockClosed(_ block: YamlFrontMatterBlock)
}

extension FrontMatterParser {
    public func onBlockClosed(_ block: YamlFrontMatterBlock) {}
}

/// 对应 Java `FrontMatterParser.SeparatorRole`
public enum SeparatorRole {
    case blockEnd
    case content
}

/// 对应 Java `FrontMatterParser.Factory`
public protocol FrontMatterParserFactory {
    func create() -> any FrontMatterParser
}
