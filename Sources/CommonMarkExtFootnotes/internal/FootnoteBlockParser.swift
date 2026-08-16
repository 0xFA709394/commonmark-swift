#if !COCOAPODS
import CommonMark
#endif

/// Parser for a single `FootnoteDefinition` block.
///
/// 移植自 org.commonmark.ext.footnotes.internal.FootnoteBlockParser
final class FootnoteBlockParser: AbstractBlockParser {

    private let footnoteBlock: FootnoteDefinition

    init(_ label: String) {
        self.footnoteBlock = FootnoteDefinition(label)
    }

    override var block: FootnoteDefinition { footnoteBlock }

    override var isContainer: Bool { true }

    override func canContain(_ childBlock: Block) -> Bool { true }

    override func tryContinue(_ parserState: ParserState) -> BlockContinue? {
        if parserState.indent >= 4 {
            // It looks like content needs to be indented by 4 so that it's part of a footnote
            // (instead of starting a new block).
            return BlockContinue.atColumn(4)
        } else if parserState.isBlank {
            // A blank line doesn't finish a footnote yet. If there's another line with indent
            // >= 4 after it, that should result in another paragraph in this footnote definition.
            return BlockContinue.atIndex(parserState.index)
        } else {
            // We're not continuing to give other block parsers a chance to interrupt this
            // definition. But if no other block parser applied (including another
            // FootnotesBlockParser), we will accept the line via lazy continuation (same as a
            // block quote).
            return BlockContinue.none()
        }
    }

    override func getDefinitions() -> [any AnyDefinitionMap] {
        let map = DefinitionMap<FootnoteDefinition>(FootnoteDefinition.self)
        map.putIfAbsent(footnoteBlock.label, footnoteBlock)
        return [map]
    }

    final class Factory: BlockParserFactory {

        init() {}

        func tryStart(_ state: ParserState, _ matchedBlockParser: MatchedBlockParser) -> BlockStart? {
            if state.indent >= 4 {
                return BlockStart.none()
            }
            var index = state.nextNonSpaceIndex
            let content = state.line.content
            if content.charAt(index) != "[" || index + 1 >= content.utf16Count {
                return BlockStart.none()
            }
            index += 1
            if content.charAt(index) != "^" || index + 1 >= content.utf16Count {
                return BlockStart.none()
            }
            // Now at first label character (if any)
            index += 1
            let labelStart = index

            for i in labelStart..<content.utf16Count {
                let c = content.charAt(i)
                switch c {
                case "]":
                    if i > labelStart
                        && i + 1 < content.utf16Count
                        && content.charAt(i + 1) == ":"
                    {
                        let label = content.utf16Substring(from: labelStart, to: i)
                        // After the colon, any number of spaces is skipped (not part of the
                        // content)
                        let afterSpaces =
                            Characters.skipSpaceTab(content, i + 2, content.utf16Count)
                        return BlockStart.of(FootnoteBlockParser(label))
                            .atIndex(afterSpaces)
                    } else {
                        return BlockStart.none()
                    }
                case " ", "\r", "\n", "\0", "\t":
                    return BlockStart.none()
                default:
                    break
                }
            }

            return BlockStart.none()
        }
    }
}
