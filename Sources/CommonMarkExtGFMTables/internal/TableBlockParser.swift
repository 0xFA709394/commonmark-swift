#if !COCOAPODS
import CommonMark
#endif

/// 移植自 org.commonmark.ext.gfm.tables.internal.TableBlockParser
final class TableBlockParser: AbstractBlockParser {

    private let tableBlock = TableBlock()
    private var rowLines: [SourceLine] = []
    private let columns: [TableCellInfo]
    private let maxCells: Int?
    private var cells = 0

    private var canHaveLazyContinuationLinesValue = true

    private init(_ columns: [TableCellInfo], _ headerLine: SourceLine, _ maxCells: Int?) {
        self.columns = columns
        self.rowLines.append(headerLine)
        self.maxCells = maxCells
    }

    override var canHaveLazyContinuationLines: Bool { canHaveLazyContinuationLinesValue }

    override var block: TableBlock { tableBlock }

    override func tryContinue(_ parserState: ParserState) -> BlockContinue? {
        let content = parserState.line.content
        let pipe = content.firstIndex(of: "|", from: parserState.nextNonSpaceIndex)
        if pipe != -1 {
            if pipe == parserState.nextNonSpaceIndex {
                // If we *only* have a pipe character (and whitespace), that is not a valid table
                // row and ends the table.
                if content.skipSpaceTab(from: pipe + 1, to: content.utf16Count)
                    == content.utf16Count
                {
                    // We also don't want the pipe to be added via lazy continuation.
                    canHaveLazyContinuationLinesValue = false
                    return BlockContinue.none()
                }
            }
            return BlockContinue.atIndex(parserState.index)
        } else {
            return BlockContinue.none()
        }
    }

    override func addLine(_ line: SourceLine) {
        rowLines.append(line)
    }

    override func parseInlines(_ inlineParser: InlineParser) {
        let sourceSpans = tableBlock.sourceSpans

        let headerSourceSpan = !sourceSpans.isEmpty ? sourceSpans[0] : nil
        let head = TableHead()
        if let headerSourceSpan = headerSourceSpan {
            head.addSourceSpan(headerSourceSpan)
        }
        tableBlock.appendChild(head)

        let headerRow = TableRow()
        headerRow.setSourceSpans(head.sourceSpans)
        head.appendChild(headerRow)

        let headerCells = TableBlockParser.split(rowLines[0])
        let headerColumns = headerCells.count
        for i in 0..<headerColumns {
            let cell = headerCells[i]
            if let tableCell = parseCell(cell, i, inlineParser) {
                tableCell.header = true
                headerRow.appendChild(tableCell)
            }
        }

        var body: TableBody? = nil
        // Body starts at index 2. 0 is header, 1 is separator.
        for rowIndex in 2..<rowLines.count {
            let rowLine = rowLines[rowIndex]
            let sourceSpan = rowIndex < sourceSpans.count ? sourceSpans[rowIndex] : nil
            let cells = TableBlockParser.split(rowLine)
            let row = TableRow()
            if let sourceSpan = sourceSpan {
                row.addSourceSpan(sourceSpan)
            }

            // Body can not have more columns than head
            for i in 0..<headerColumns {
                let cell = i < cells.count ? cells[i] : SourceLine(content: "", span: nil)
                if let tableCell = parseCell(cell, i, inlineParser) {
                    row.appendChild(tableCell)
                }
            }

            if body == nil {
                // It's valid to have a table without body. In that case, don't add an empty
                // TableBody node.
                body = TableBody()
                tableBlock.appendChild(body!)
            }
            body!.appendChild(row)
            if let sourceSpan = sourceSpan {
                body!.addSourceSpan(sourceSpan)
            }
        }
    }

    /// 解析并创建单元格;达到 `maxCells` 上限时返回 `nil`(该单元格被丢弃)。
    ///
    /// 偏差说明:Java 在超限时抛 IllegalArgumentException(可捕获);Swift 的 precondition
    /// 不可捕获,会使 DoS 防护本身成为崩溃向量,故改为静默截断——达到上限后不再新建
    /// 单元格,保留已解析部分。
    private func parseCell(_ cell: SourceLine, _ column: Int, _ inlineParser: InlineParser) -> TableCell? {
        if let maxCells = maxCells {
            if cells >= maxCells {
                return nil
            }
            cells += 1
        }
        let tableCell = TableCell()
        if let sourceSpan = cell.sourceSpan {
            tableCell.addSourceSpan(sourceSpan)
        }

        if column < columns.count {
            let cellInfo = columns[column]
            tableCell.alignment = cellInfo.alignment
            tableCell.width = cellInfo.width
        }

        let content = cell.content
        let start = content.skipSpaceTab(from: 0, to: content.utf16Count)
        let end = content.skipSpaceTabBackwards(from: content.utf16Count - 1, to: start)
        inlineParser.parse(SourceLines(cell.substring(start, end + 1)), tableCell)

        return tableCell
    }

    private static func split(_ line: SourceLine) -> [SourceLine] {
        let row = line.content
        let nonSpace = row.skipSpaceTab(from: 0, to: row.utf16Count)
        var cellStart = nonSpace
        var cellEnd = row.utf16Count
        if row.charAt(nonSpace) == "|" {
            // This row has leading/trailing pipes - skip the leading pipe
            cellStart = nonSpace + 1
            // Strip whitespace from the end but not the pipe or we could miss an empty ("||")
            // cell
            let nonSpaceEnd = row.skipSpaceTabBackwards(from: row.utf16Count - 1, to: cellStart)
            cellEnd = nonSpaceEnd + 1
        }
        var cells: [SourceLine] = []
        var sb = ""
        var i = cellStart
        while i < cellEnd {
            let c = row.charAt(i)
            switch c {
            case "\\":
                if i + 1 < cellEnd && row.charAt(i + 1) == "|" {
                    // Pipe is special for table parsing. An escaped pipe doesn't result in a new
                    // cell, but is passed down to inline parsing as an unescaped pipe. Note that
                    // that applies even for the `\|` in an input like `\\|` - in other words,
                    // table parsing doesn't support escaping backslashes.
                    sb.append("|")
                    i += 1
                } else {
                    // Preserve backslash before other characters or at end of line.
                    sb.append("\\")
                }
            case "|":
                cells.append(SourceLine(content: sb, span: line.substring(cellStart, i).sourceSpan))
                sb = ""
                // + 1 to skip the pipe itself for the next cell's span
                cellStart = i + 1
            default:
                sb.append(c)
            }
            i += 1
        }
        if !sb.isEmpty {
            cells.append(
                SourceLine(content: sb, span: line.substring(cellStart, line.content.utf16Count).sourceSpan))
        }
        return cells
    }

    // Examples of valid separators:
    //
    // |-
    // -|
    // |-|
    // -|-
    // |-|-|
    // --- | ---
    private static func parseSeparator(_ s: String) -> [TableCellInfo]? {
        var columns: [TableCellInfo] = []
        var pipes = 0
        var valid = false
        var i = 0
        var width = 0
        while i < s.utf16Count {
            let c = s.charAt(i)
            switch c {
            case "|":
                i += 1
                pipes += 1
                if pipes > 1 {
                    // More than one adjacent pipe not allowed
                    return nil
                }
                // Need at lest one pipe, even for a one column table
                valid = true
            case "-", ":":
                if pipes == 0 && !columns.isEmpty {
                    // Need a pipe after the first column (first column doesn't need to start
                    // with one)
                    return nil
                }
                var left = false
                var right = false
                if c == ":" {
                    left = true
                    i += 1
                    width += 1
                }
                var haveDash = false
                while i < s.utf16Count && s.charAt(i) == "-" {
                    i += 1
                    width += 1
                    haveDash = true
                }
                if !haveDash {
                    // Need at least one dash
                    return nil
                }
                if i < s.utf16Count && s.charAt(i) == ":" {
                    right = true
                    i += 1
                    width += 1
                }
                columns.append(TableCellInfo(getAlignment(left, right), width))
                width = 0
                // Next, need another pipe
                pipes = 0
            case " ", "\t":
                // White space is allowed between pipes and columns
                i += 1
            default:
                // Any other character is invalid
                return nil
            }
        }
        if !valid {
            return nil
        }
        return columns
    }

    private static func getAlignment(_ left: Bool, _ right: Bool) -> TableCell.Alignment? {
        if left && right {
            return .center
        } else if left {
            return .left
        } else if right {
            return .right
        } else {
            return nil
        }
    }

    final class Factory: AbstractBlockParserFactory {

        private let maxCells: Int?

        init(_ maxCells: Int?) {
            self.maxCells = maxCells
        }

        override func tryStart(_ state: ParserState, _ matchedBlockParser: MatchedBlockParser) -> BlockStart? {
            let paragraphLines = matchedBlockParser.paragraphLines.lines
            if paragraphLines.isEmpty {
                return BlockStart.none()
            }
            let previousLine = paragraphLines[paragraphLines.count - 1].content
            if previousLine.firstIndex(of: "|", from: 0) != -1 {
                let line = state.line
                let separatorLine = line.substring(state.index, line.content.utf16Count)
                if let columns = TableBlockParser.parseSeparator(separatorLine.content),
                    !columns.isEmpty
                {
                    let paragraph = paragraphLines[paragraphLines.count - 1]
                    let headerCells = TableBlockParser.split(paragraph)
                    if columns.count >= headerCells.count {
                        let parser = TableBlockParser(columns, paragraph, maxCells)
                        return BlockStart.of(parser)
                            .atIndex(state.index)
                            .replaceParagraphLines(1)
                    }
                }
            }
            return BlockStart.none()
        }
    }

    private struct TableCellInfo {
        let alignment: TableCell.Alignment?
        let width: Int

        init(_ alignment: TableCell.Alignment?, _ width: Int) {
            self.alignment = alignment
            self.width = width
        }
    }
}
