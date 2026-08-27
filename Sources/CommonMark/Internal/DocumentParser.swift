/// 移植自 org.commonmark.internal.DocumentParser
///
/// 偏差说明:
/// - Java 的 `Set<Class<? extends Block>>` 用 `[Block.Type]` 有序数组 +
///   `ObjectIdentifier` 字典表达(保持迭代顺序,Java 用 LinkedHashSet);
/// - `parse(Reader)` 不移植(见设计文档 §5);
/// - Java 抛 IllegalArgumentException 处用 precondition。
final class DocumentParser: ParserState {

    /// 有序(对应 Java LinkedHashSet 的迭代序,即核心工厂的注册优先级序)
    private static let coreFactoryTypes: [Block.Type] = [
        BlockQuote.self,
        Heading.self,
        FencedCodeBlock.self,
        HtmlBlock.self,
        ThematicBreak.self,
        ListBlock.self,
        IndentedCodeBlock.self,
    ]

    private static let nodesToCoreFactories: [ObjectIdentifier: any BlockParserFactory] = [
        ObjectIdentifier(BlockQuote.self): BlockQuoteParser.Factory(),
        ObjectIdentifier(Heading.self): HeadingParser.Factory(),
        ObjectIdentifier(FencedCodeBlock.self): FencedCodeBlockParser.Factory(),
        ObjectIdentifier(HtmlBlock.self): HtmlBlockParser.Factory(),
        ObjectIdentifier(ThematicBreak.self): ThematicBreakParser.Factory(),
        ObjectIdentifier(ListBlock.self): ListBlockParser.Factory(),
        ObjectIdentifier(IndentedCodeBlock.self): IndentedCodeBlockParser.Factory(),
    ]

    private(set) var line = SourceLine(content: "", span: nil)

    /// Line index (0-based)
    private var lineIndex = -1

    /// current index (offset) in input line (0-based)
    private(set) var index = 0

    /// current column of input line (tab causes column to go to next 4-space tab stop) (0-based)
    private(set) var column = 0

    /// if the current column is within a tab character (partially consumed tab)
    private var columnIsInTab = false

    private var nextNonSpace = 0
    private var nextNonSpaceColumn = 0
    private(set) var indent = 0
    private var blank = false

    private let blockParserFactories: [any BlockParserFactory]
    private let inlineParserFactory: any InlineParserFactory
    private let inlineContentParserFactories: [any InlineContentParserFactory]
    private let delimiterProcessors: [any DelimiterProcessor]
    private let linkProcessors: [any LinkProcessor]
    private let linkMarkers: Set<Character>
    private let includeSourceSpans: IncludeSourceSpans
    private let maxOpenBlockParsers: Int
    private let maxInlineNesting: Int
    private let documentBlockParser = DocumentBlockParser()
    private let definitions = Definitions()

    private var openBlockParsers: [OpenBlockParser] = []
    private var allBlockParsers: [any BlockParser] = []

    init(
        _ blockParserFactories: [any BlockParserFactory],
        _ inlineParserFactory: any InlineParserFactory,
        _ inlineContentParserFactories: [any InlineContentParserFactory],
        _ delimiterProcessors: [any DelimiterProcessor],
        _ linkProcessors: [any LinkProcessor],
        _ linkMarkers: Set<Character>,
        _ includeSourceSpans: IncludeSourceSpans,
        _ maxOpenBlockParsers: Int,
        _ maxInlineNesting: Int
    ) {
        self.blockParserFactories = blockParserFactories
        self.inlineParserFactory = inlineParserFactory
        self.inlineContentParserFactories = inlineContentParserFactories
        self.delimiterProcessors = delimiterProcessors
        self.linkProcessors = linkProcessors
        self.linkMarkers = linkMarkers
        self.includeSourceSpans = includeSourceSpans
        self.maxOpenBlockParsers = maxOpenBlockParsers
        self.maxInlineNesting = maxInlineNesting

        activateBlockParser(OpenBlockParser(documentBlockParser, 0))
    }

    static var defaultBlockParserTypes: [Block.Type] {
        coreFactoryTypes
    }

    static func calculateBlockParserFactories(
        _ customBlockParserFactories: [any BlockParserFactory],
        _ enabledBlockTypes: [Block.Type]
    ) -> [any BlockParserFactory] {
        // By having the custom factories come first, extensions are able to change behavior of
        // core syntax.
        var list = customBlockParserFactories
        for blockType in enabledBlockTypes {
            if let factory = nodesToCoreFactories[ObjectIdentifier(blockType)] {
                list.append(factory)
            }
        }
        return list
    }

    static func checkEnabledBlockTypes(_ enabledBlockTypes: [Block.Type]) {
        for enabledBlockType in enabledBlockTypes {
            precondition(
                nodesToCoreFactories[ObjectIdentifier(enabledBlockType)] != nil,
                "Can't enable block type \(enabledBlockType), possible options are: \(coreFactoryTypes)"
            )
        }
    }

    /// The main parsing function. Returns a parsed document AST.
    func parse(_ input: String) -> Document {
        var lineStart = 0
        while true {
            let lineBreak = input.firstLineBreakIndex(from: lineStart)
            if lineBreak == -1 { break }
            let line = input.utf16Substring(from: lineStart, to: lineBreak)
            parseLine(line, lineStart)
            if lineBreak + 1 < input.utf16Count
                && input.charAt(lineBreak) == "\r"
                && input.charAt(lineBreak + 1) == "\n"
            {
                lineStart = lineBreak + 2
            } else {
                lineStart = lineBreak + 1
            }
        }
        if !input.isEmpty && (lineStart == 0 || lineStart < input.utf16Count) {
            let line = input.utf16Substring(from: lineStart, to: input.utf16Count)
            parseLine(line, lineStart)
        }

        return finalizeAndProcess()
    }

    // MARK: - ParserState

    var nextNonSpaceIndex: Int { nextNonSpace }
    var isBlank: Bool { blank }
    var activeBlockParser: any BlockParser {
        openBlockParsers[openBlockParsers.count - 1].blockParser
    }

    /**
     * Analyze a line of text and update the document appropriately. We parse markdown text by
     * calling this on each line of input, then finalizing the document.
     */
    private func parseLine(_ ln: String, _ inputIndex: Int) {
        setLine(ln, inputIndex)

        // For each containing block, try to parse the associated line start.
        // The document will always match, so we can skip the first block parser and start at 1
        // matches
        var matches = 1
        var i = 1
        while i < openBlockParsers.count {
            let openBlockParser = openBlockParsers[i]
            let blockParser = openBlockParser.blockParser
            findNextNonSpace()

            let result = blockParser.tryContinue(self)
            if let blockContinue = result {
                openBlockParser.sourceIndex = index
                if blockContinue.finalize {
                    addSourceSpans()
                    closeBlockParsers(openBlockParsers.count - i)
                    return
                } else {
                    if blockContinue.newIndex != -1 {
                        setNewIndex(blockContinue.newIndex)
                    } else if blockContinue.newColumn != -1 {
                        setNewColumn(blockContinue.newColumn)
                    }
                    matches += 1
                }
            } else {
                break
            }
            i += 1
        }

        var unmatchedBlocks = openBlockParsers.count - matches
        var blockParser = openBlockParsers[matches - 1].blockParser
        var startedNewBlock = false

        var lastIndex = index

        // Unless last matched container is a code block, try new container starts,
        // adding children to the last matched container:
        var tryBlockStarts =
            blockParser.block is Paragraph || blockParser.isContainer
        while tryBlockStarts {
            lastIndex = index
            findNextNonSpace()

            // this is a little performance optimization:
            if blank
                || (indent < Parsing.codeBlockIndent
                    && line.content.isLetter(at: nextNonSpace))
            {
                setNewIndex(nextNonSpace)
                break
            }

            guard let blockStart = findBlockStart(blockParser) else {
                setNewIndex(nextNonSpace)
                break
            }

            startedNewBlock = true
            let sourceIndex = index

            // We're starting a new block. If we have any previous blocks that need to be closed,
            // we need to do it now.
            if unmatchedBlocks > 0 {
                closeBlockParsers(unmatchedBlocks)
                unmatchedBlocks = 0
            }

            if blockStart.newIndex != -1 {
                setNewIndex(blockStart.newIndex)
            } else if blockStart.newColumn != -1 {
                setNewColumn(blockStart.newColumn)
            }

            var replacedSourceSpans: [SourceSpan]? = nil
            if blockStart.replaceParagraphLines >= 1
                || blockStart.replaceActiveBlockParser
            {
                let activeBlockParser = activeBlockParser
                if let paragraphParser = activeBlockParser as? ParagraphParser {
                    let lines =
                        blockStart.replaceActiveBlockParser
                        ? Int.max
                        : blockStart.replaceParagraphLines
                    replacedSourceSpans = replaceParagraphLines(lines, paragraphParser)
                } else if blockStart.replaceActiveBlockParser {
                    replacedSourceSpans = prepareActiveBlockParserForReplacement(activeBlockParser)
                }
            }

            for newBlockParser in blockStart.blockParsers {
                addChild(OpenBlockParser(newBlockParser, sourceIndex))
                if let replacedSourceSpans = replacedSourceSpans {
                    newBlockParser.block.setSourceSpans(replacedSourceSpans)
                }
                blockParser = newBlockParser
                tryBlockStarts = newBlockParser.isContainer
            }
        }

        // What remains at the offset is a text line. Add the text to the
        // appropriate block.

        // First check for a lazy continuation line
        if !startedNewBlock
            && !blank
            && activeBlockParser.canHaveLazyContinuationLines
        {
            openBlockParsers[openBlockParsers.count - 1].sourceIndex = lastIndex
            // lazy paragraph continuation
            addLine()

        } else {

            // finalize any blocks not matched
            if unmatchedBlocks > 0 {
                closeBlockParsers(unmatchedBlocks)
            }

            if !blockParser.isContainer {
                addLine()
            } else if !blank {
                // create paragraph container for line
                let paragraphParser = ParagraphParser()
                addChild(OpenBlockParser(paragraphParser, lastIndex))
                addLine()
            } else {
                // This can happen for a list item like this:
                //     *
                //     list item
                //
                // The first line does not start a paragraph yet, but we still want to record
                // source positions.
                addSourceSpans()
            }
        }
    }

    private func setLine(_ ln: String, _ inputIndex: Int) {
        lineIndex += 1
        index = 0
        column = 0
        columnIsInTab = false

        let lineContent = DocumentParser.prepareLine(ln)
        var sourceSpan: SourceSpan? = nil
        if includeSourceSpans != .none {
            sourceSpan = SourceSpan(lineIndex: lineIndex, columnIndex: 0, inputIndex: inputIndex, length: lineContent.utf16Count)
        }
        line = SourceLine(content: lineContent, span: sourceSpan)
    }

    private func findNextNonSpace() {
        var i = index
        var cols = column

        blank = true
        let length = line.content.utf16Count
        while i < length {
            let c = line.content.charAt(i)
            switch c {
            case " ":
                i += 1
                cols += 1
                continue
            case "\t":
                i += 1
                cols += (4 - (cols % 4))
                continue
            default:
                break
            }
            blank = false
            break
        }

        nextNonSpace = i
        nextNonSpaceColumn = cols
        indent = nextNonSpaceColumn - column
    }

    private func setNewIndex(_ newIndex: Int) {
        if newIndex >= nextNonSpace {
            // We can start from here, no need to calculate tab stops again
            index = nextNonSpace
            column = nextNonSpaceColumn
        }
        let length = line.content.utf16Count
        while index < newIndex && index != length {
            advance()
        }
        // If we're going to an index as opposed to a column, we're never within a tab
        columnIsInTab = false
    }

    private func setNewColumn(_ newColumn: Int) {
        if newColumn >= nextNonSpaceColumn {
            // We can start from here, no need to calculate tab stops again
            index = nextNonSpace
            column = nextNonSpaceColumn
        }
        let length = line.content.utf16Count
        while column < newColumn && index != length {
            advance()
        }
        if column > newColumn {
            // Last character was a tab and we overshot our target
            index -= 1
            column = newColumn
            columnIsInTab = true
        } else {
            columnIsInTab = false
        }
    }

    private func advance() {
        let c = line.content.charAt(index)
        index += 1
        if c == "\t" {
            column += Parsing.columnsToNextTabStop(column)
        } else {
            column += 1
        }
    }

    /// Add line content to the active block parser. We assume it can accept lines -- that check
    /// should be done before calling this.
    private func addLine() {
        let content: String
        if columnIsInTab {
            // Our column is in a partially consumed tab. Expand the remaining columns (to the
            // next tab stop) to spaces.
            let afterTab = index + 1
            let rest = line.content.utf16Substring(from: afterTab, to: line.content.utf16Count)
            let spaces = Parsing.columnsToNextTabStop(column)
            content = String(repeating: " ", count: spaces) + rest
        } else if index == 0 {
            content = line.content
        } else {
            content = line.content.utf16Substring(from: index, to: line.content.utf16Count)
        }
        var sourceSpan: SourceSpan? = nil
        if includeSourceSpans == .blocksAndInlines && index < line.sourceSpan!.length {
            // Note that if we're in a partially-consumed tab the length of the source span and
            // the content don't match.
            sourceSpan = line.sourceSpan!.subSpan(index)
        }
        activeBlockParser.addLine(SourceLine(content: content, span: sourceSpan))
        addSourceSpans()
    }

    private func addSourceSpans() {
        if includeSourceSpans != .none {
            // Don't add source spans for Document itself (it would get the whole source text),
            // so start at 1, not 0
            for i in 1..<openBlockParsers.count {
                let openBlockParser = openBlockParsers[i]
                // In case of a lazy continuation line, the index is less than where the block
                // parser would expect the contents to start, so let's use whichever is smaller.
                let blockIndex = min(openBlockParser.sourceIndex, index)
                let length = line.content.utf16Count - blockIndex
                if length != 0 {
                    openBlockParser.blockParser.addSourceSpan(
                        line.sourceSpan!.subSpan(blockIndex))
                }
            }
        }
    }

    private func findBlockStart(_ blockParser: any BlockParser) -> BlockStart? {
        if openBlockParsers.count > maxOpenBlockParsers {
            return nil
        }
        let matchedBlockParser = MatchedBlockParserImpl(blockParser)
        for blockParserFactory in blockParserFactories {
            if let result = blockParserFactory.tryStart(self, matchedBlockParser) {
                return result
            }
        }
        return nil
    }

    /// Walk through a block & children recursively, parsing string content into inline content
    /// where appropriate.
    private func processInlines() {
        let context = InlineParserContextImpl(
            inlineContentParserFactories,
            delimiterProcessors,
            linkProcessors,
            linkMarkers,
            maxInlineNesting,
            definitions)
        let inlineParser = inlineParserFactory.create(context)

        for blockParser in allBlockParsers {
            blockParser.parseInlines(inlineParser)
        }
    }

    /// Add block of type tag as a child of the tip. If the tip can't accept children, close and
    /// finalize it and try its parent, and so on until we find a block that can accept children.
    private func addChild(_ openBlockParser: OpenBlockParser) {
        while !activeBlockParser.canContain(openBlockParser.blockParser.block) {
            closeBlockParsers(1)
        }

        activeBlockParser.block.appendChild(openBlockParser.blockParser.block)
        activateBlockParser(openBlockParser)
    }

    private func activateBlockParser(_ openBlockParser: OpenBlockParser) {
        openBlockParsers.append(openBlockParser)
    }

    private func deactivateBlockParser() -> OpenBlockParser {
        openBlockParsers.removeLast()
    }

    private func replaceParagraphLines(_ lines: Int, _ paragraphParser: ParagraphParser) -> [SourceSpan] {
        // Remove lines from paragraph as the new block is using them.
        // If all lines are used, this also unlinks the Paragraph block.
        let sourceSpans = paragraphParser.removeLines(lines)
        // Close the paragraph block parser, which will finalize it.
        closeBlockParsers(1)
        return sourceSpans
    }

    private func prepareActiveBlockParserForReplacement(_ blockParser: any BlockParser) -> [SourceSpan] {
        // Note that we don't want to parse inlines here, as it's getting replaced.
        _ = deactivateBlockParser()

        // Do this so that source positions are calculated, which we will carry over to the
        // replacing block.
        blockParser.closeBlock()
        blockParser.block.unlink()
        return blockParser.block.sourceSpans
    }

    private func finalizeAndProcess() -> Document {
        closeBlockParsers(openBlockParsers.count)
        processInlines()
        return documentBlockParser.block
    }

    private func closeBlockParsers(_ count: Int) {
        for _ in 0..<count {
            let blockParser = deactivateBlockParser().blockParser
            finalize(blockParser)
            // Remember for inline parsing. Note that a lot of blocks don't need inline parsing.
            // We could have a separate interface (e.g. BlockParserWithInlines) so that we only
            // have to remember those that actually have inlines to parse.
            allBlockParsers.append(blockParser)
        }
    }

    /// Finalize a block. Close it and do any necessary postprocessing, e.g. setting the content
    /// of blocks and collecting link reference definitions from paragraphs.
    private func finalize(_ blockParser: any BlockParser) {
        addDefinitionsFrom(blockParser)
        blockParser.closeBlock()
    }

    private func addDefinitionsFrom(_ blockParser: any BlockParser) {
        for definitionMap in blockParser.getDefinitions() {
            definitions.addDefinitions(definitionMap)
        }
    }

    /// Prepares the input line replacing `\0`
    private static func prepareLine(_ line: String) -> String {
        if !line.contains("\0") {
            return line
        } else {
            return line.replacingOccurrences(of: "\0", with: "\u{FFFD}")
        }
    }

    private final class MatchedBlockParserImpl: MatchedBlockParser {

        private let matched: any BlockParser

        init(_ matchedBlockParser: any BlockParser) {
            self.matched = matchedBlockParser
        }

        var matchedBlockParser: any BlockParser { matched }

        var paragraphLines: SourceLines {
            if let paragraphParser = matched as? ParagraphParser {
                return paragraphParser.getParagraphLines()
            }
            return SourceLines()
        }
    }

    private final class OpenBlockParser {
        let blockParser: any BlockParser
        var sourceIndex: Int

        init(_ blockParser: any BlockParser, _ sourceIndex: Int) {
            self.blockParser = blockParser
            self.sourceIndex = sourceIndex
        }
    }
}
