/// 移植自 org.commonmark.internal.ParagraphParser
final class ParagraphParser: AbstractBlockParser {

    private let paragraphBlock = Paragraph()
    private let linkReferenceDefinitionParser = LinkReferenceDefinitionParser()

    override var canHaveLazyContinuationLines: Bool { true }

    override var block: Paragraph { paragraphBlock }

    override func tryContinue(_ parserState: ParserState) -> BlockContinue? {
        if !parserState.isBlank {
            return BlockContinue.atIndex(parserState.index)
        } else {
            return BlockContinue.none()
        }
    }

    override func addLine(_ line: SourceLine) {
        linkReferenceDefinitionParser.parse(line)
    }

    override func addSourceSpan(_ sourceSpan: SourceSpan) {
        // Some source spans might belong to link reference definitions, others to the paragraph.
        // The parser will handle that.
        linkReferenceDefinitionParser.addSourceSpan(sourceSpan)
    }

    override func getDefinitions() -> [any AnyDefinitionMap] {
        let map = DefinitionMap<LinkReferenceDefinition>(LinkReferenceDefinition.self)
        for def in linkReferenceDefinitionParser.getDefinitions() {
            map.putIfAbsent(def.label ?? "", def)
        }
        return [map]
    }

    override func closeBlock() {
        for def in linkReferenceDefinitionParser.getDefinitions() {
            paragraphBlock.insertBefore(def)
        }

        if linkReferenceDefinitionParser.getParagraphLines().isEmpty {
            paragraphBlock.unlink()
        } else {
            paragraphBlock.setSourceSpans(linkReferenceDefinitionParser.getParagraphSourceSpans())
        }
    }

    override func parseInlines(_ inlineParser: InlineParser) {
        let lines = linkReferenceDefinitionParser.getParagraphLines()
        if !lines.isEmpty {
            inlineParser.parse(lines, paragraphBlock)
        }
    }

    func getParagraphLines() -> SourceLines {
        linkReferenceDefinitionParser.getParagraphLines()
    }

    func removeLines(_ lines: Int) -> [SourceSpan] {
        linkReferenceDefinitionParser.removeLines(lines)
    }
}
