#if !COCOAPODS
import CommonMark
#endif
import Foundation

/// 移植自 org.commonmark.ext.front.matter.internal.YamlFrontMatterBlockParser
final class YamlFrontMatterBlockParser: AbstractBlockParser {
    /// Java: "^-{3}(\\s.*)?"(\s → ASCII 空白展开)
    private static let regexBegin = try! NSRegularExpression(pattern: "^-{3}([ \t\n\u{B}\u{C}\r].*)?")
    /// Java: "^(-{3}|\\.{3})(\\s.*)?"
    private static let regexEnd = try! NSRegularExpression(pattern: "^(-{3}|\\.{3})([ \t\n\u{B}\u{C}\r].*)?")

    private let yamlBlock = YamlFrontMatterBlock()
    private let frontMatterParser: any FrontMatterParser

    init(_ frontMatterParser: any FrontMatterParser) {
        self.frontMatterParser = frontMatterParser
    }

    override var block: Block { yamlBlock }

    override func tryContinue(_ parserState: ParserState) -> BlockContinue? {
        let line = parserState.line

        let content = line.content
        let fullRange = NSRange(location: 0, length: content.utf16Count)
        if let match = YamlFrontMatterBlockParser.regexEnd.firstMatch(in: content, range: fullRange),
            match.range == fullRange
        {
            switch frontMatterParser.onEndingSeparator(yamlBlock, line) {
            case .blockEnd:
                return BlockContinue.finished()
            case .content:
                return BlockContinue.atIndex(parserState.index)
            }
        }

        frontMatterParser.onNextLine(yamlBlock, line)
        return BlockContinue.atIndex(parserState.index)
    }

    /// 块关闭(遇到结束符或文档结束)时通知 frontMatterParser,确保未闭合 front matter 的待定键不丢失
    override func closeBlock() {
        frontMatterParser.onBlockClosed(yamlBlock)
    }

    final class Factory: AbstractBlockParserFactory {
        private let frontMatterParserFactory: any FrontMatterParserFactory

        init(_ factory: any FrontMatterParserFactory) {
            self.frontMatterParserFactory = factory
        }

        override func tryStart(_ state: ParserState, _ matchedBlockParser: MatchedBlockParser) -> BlockStart? {
            let line = state.line.content
            let parentParser = matchedBlockParser.matchedBlockParser
            // check whether this line is the first line of whole document or not
            let fullRange = NSRange(location: 0, length: line.utf16Count)
            if parentParser.block is Document
                && parentParser.block.firstChild == nil
                && YamlFrontMatterBlockParser.regexBegin.firstMatch(in: line, range: fullRange)?.range == fullRange
            {
                return BlockStart.of(YamlFrontMatterBlockParser(frontMatterParserFactory.create()))
                    .atIndex(state.nextNonSpaceIndex)
            }

            return BlockStart.none()
        }
    }
}
