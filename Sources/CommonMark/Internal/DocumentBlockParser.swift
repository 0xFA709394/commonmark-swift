/// 移植自 org.commonmark.internal.DocumentBlockParser
final class DocumentBlockParser: AbstractBlockParser {

    private let document = Document()

    override var isContainer: Bool { true }

    override func canContain(_ childBlock: Block) -> Bool { true }

    override var block: Document { document }

    override func continueParsing(_ parserState: ParserState) -> BlockContinue? {
        .atIndex(parserState.index)
    }
}
