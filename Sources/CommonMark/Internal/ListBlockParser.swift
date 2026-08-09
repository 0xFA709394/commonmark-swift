/// 移植自 org.commonmark.internal.ListBlockParser
final class ListBlockParser: AbstractBlockParser {

    private let listBlock: ListBlock

    private var hadBlankLine = false
    private var linesAfterBlank = 0

    init(_ block: ListBlock) {
        self.listBlock = block
    }

    override var isContainer: Bool { true }

    override func canContain(_ childBlock: Block) -> Bool {
        if childBlock is ListItem {
            // Another list item is added to this list block. If the previous line was blank,
            // that means this list block is "loose" (not tight).
            //
            // spec: A list is loose if any of its constituent list items are separated by blank
            // lines
            if hadBlankLine && linesAfterBlank == 1 {
                listBlock.tight = false
                hadBlankLine = false
            }
            return true
        } else {
            return false
        }
    }

    override var block: ListBlock { listBlock }

    override func tryContinue(_ parserState: ParserState) -> BlockContinue? {
        if parserState.isBlank {
            hadBlankLine = true
            linesAfterBlank = 0
        } else if hadBlankLine {
            linesAfterBlank += 1
        }
        // List blocks themselves don't have any markers, only list items. So try to stay in the
        // list. If there is a block start other than list item, canContain makes sure that this
        // list is closed.
        return BlockContinue.atIndex(parserState.index)
    }

    /// Parse a list marker and return data on the marker or nil.
    private static func parseList(
        _ line: String,
        _ markerIndex: Int,
        _ markerColumn: Int,
        _ inParagraph: Bool
    ) -> ListData? {
        guard let listMarker = parseListMarker(line, markerIndex) else {
            return nil
        }
        let listBlock = listMarker.listBlock

        let indexAfterMarker = listMarker.indexAfterMarker
        let markerLength = indexAfterMarker - markerIndex
        // marker doesn't include tabs, so counting them as columns directly is ok
        let columnAfterMarker = markerColumn + markerLength
        // the column within the line where the content starts
        var contentColumn = columnAfterMarker

        // See at which column the content starts if there is content
        var hasContent = false
        let length = line.utf16Count
        for i in indexAfterMarker..<length {
            let c = line.charAt(i)
            if c == "\t" {
                contentColumn += Parsing.columnsToNextTabStop(contentColumn)
            } else if c == " " {
                contentColumn += 1
            } else {
                hasContent = true
                break
            }
        }

        if inParagraph {
            // If the list item is ordered, the start number must be 1 to interrupt a paragraph.
            if let orderedList = listBlock as? OrderedList, orderedList.markerStartNumber != 1 {
                return nil
            }
            // Empty list item can not interrupt a paragraph.
            if !hasContent {
                return nil
            }
        }

        if !hasContent || (contentColumn - columnAfterMarker) > Parsing.codeBlockIndent {
            // If this line is blank or has a code block, default to 1 space after marker
            contentColumn = columnAfterMarker + 1
        }

        return ListData(listBlock, contentColumn)
    }

    private static func parseListMarker(_ line: String, _ index: Int) -> ListMarkerData? {
        let c = line.charAt(index)
        switch c {
        // spec: A bullet list marker is a -, +, or * character.
        case "-", "+", "*":
            if isSpaceTabOrEnd(line, index + 1) {
                let bulletList = BulletList()
                bulletList.marker = String(c)
                return ListMarkerData(bulletList, index + 1)
            } else {
                return nil
            }
        default:
            return parseOrderedList(line, index)
        }
    }

    // spec: An ordered list marker is a sequence of 1-9 arabic digits (0-9), followed by either a
    // `.` character or a `)` character.
    private static func parseOrderedList(_ line: String, _ index: Int) -> ListMarkerData? {
        var digits = 0
        let length = line.utf16Count
        for i in index..<length {
            let c = line.charAt(i)
            switch c {
            case "0", "1", "2", "3", "4", "5", "6", "7", "8", "9":
                digits += 1
                if digits > 9 {
                    return nil
                }
            case ".", ")":
                if digits >= 1 && isSpaceTabOrEnd(line, i + 1) {
                    let number = line.utf16Substring(from: index, to: i)
                    let orderedList = OrderedList()
                    orderedList.markerStartNumber = Int(number)
                    orderedList.markerDelimiter = String(c)
                    return ListMarkerData(orderedList, i + 1)
                } else {
                    return nil
                }
            default:
                return nil
            }
        }
        return nil
    }

    private static func isSpaceTabOrEnd(_ line: String, _ index: Int) -> Bool {
        if index < line.utf16Count {
            switch line.charAt(index) {
            case " ", "\t":
                return true
            default:
                return false
            }
        } else {
            return true
        }
    }

    /// Returns true if the two list items are of the same type, with the same delimiter and
    /// bullet character. This is used in agglomerating list items into lists.
    private static func listsMatch(_ a: ListBlock, _ b: ListBlock) -> Bool {
        if let a = a as? BulletList, let b = b as? BulletList {
            return a.marker == b.marker
        } else if let a = a as? OrderedList, let b = b as? OrderedList {
            return a.markerDelimiter == b.markerDelimiter
        }
        return false
    }

    final class Factory: AbstractBlockParserFactory {
        override func tryStart(_ state: ParserState, _ matchedBlockParser: MatchedBlockParser) -> BlockStart? {
            let matched = matchedBlockParser.matchedBlockParser

            if state.indent >= Parsing.codeBlockIndent {
                return BlockStart.none()
            }
            let markerIndex = state.nextNonSpaceIndex
            let markerColumn = state.column + state.indent
            let inParagraph = !matchedBlockParser.paragraphLines.isEmpty
            guard let listData = ListBlockParser.parseList(
                state.line.content, markerIndex, markerColumn, inParagraph)
            else {
                return BlockStart.none()
            }

            let newColumn = listData.contentColumn
            let listItemParser = ListItemParser(state.indent, newColumn - state.column)

            // prepend the list block if needed
            if !(matched is ListBlockParser)
                || !(ListBlockParser.listsMatch(matched.block as! ListBlock, listData.listBlock))
            {
                let listBlockParser = ListBlockParser(listData.listBlock)
                // We start out with assuming a list is tight. If we find a blank line, we set it
                // to loose later.
                listData.listBlock.tight = true

                return BlockStart.of(listBlockParser, listItemParser).atColumn(newColumn)
            } else {
                return BlockStart.of(listItemParser).atColumn(newColumn)
            }
        }
    }

    private final class ListData {
        let listBlock: ListBlock
        let contentColumn: Int

        init(_ listBlock: ListBlock, _ contentColumn: Int) {
            self.listBlock = listBlock
            self.contentColumn = contentColumn
        }
    }

    private final class ListMarkerData {
        let listBlock: ListBlock
        let indexAfterMarker: Int

        init(_ listBlock: ListBlock, _ indexAfterMarker: Int) {
            self.listBlock = listBlock
            self.indexAfterMarker = indexAfterMarker
        }
    }
}
