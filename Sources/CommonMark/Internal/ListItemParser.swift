/// 移植自 org.commonmark.internal.ListItemParser
final class ListItemParser: AbstractBlockParser {

    private let listItem = ListItem()

    /// Minimum number of columns that the content has to be indented (relative to the containing
    /// block) to be part of this list item.
    private let contentIndent: Int

    private var hadBlankLine = false

    init(_ markerIndent: Int, _ contentIndent: Int) {
        self.contentIndent = contentIndent
        listItem.markerIndent = markerIndent
        listItem.contentIndent = contentIndent
    }

    override var isContainer: Bool { true }

    override func canContain(_ childBlock: Block) -> Bool {
        if hadBlankLine {
            // We saw a blank line in this list item, that means the list block is loose.
            //
            // spec: if any of its constituent list items directly contain two block-level
            // elements with a blank line between them
            if let parent = listItem.blockParent as? ListBlock {
                parent.tight = false
            }
        }
        return true
    }

    override var block: ListItem { listItem }

    override func tryContinue(_ parserState: ParserState) -> BlockContinue? {
        if parserState.isBlank {
            if listItem.firstChild == nil {
                // Blank line after empty list item
                return BlockContinue.none()
            } else {
                let activeBlock = parserState.activeBlockParser.block
                // If the active block is a code block, blank lines in it should not affect if
                // the list is tight.
                hadBlankLine = activeBlock is Paragraph || activeBlock is ListItem
                return BlockContinue.atIndex(parserState.nextNonSpaceIndex)
            }
        }

        if parserState.indent >= contentIndent {
            return BlockContinue.atColumn(parserState.column + contentIndent)
        } else {
            // Note: We'll hit this case for lazy continuation lines, they will get added later.
            return BlockContinue.none()
        }
    }
}
