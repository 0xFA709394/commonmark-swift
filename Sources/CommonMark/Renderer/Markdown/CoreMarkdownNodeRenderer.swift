import Foundation

/// The node renderer that renders all the core nodes (comes last in the order of node renderers).
///
/// Note that while sometimes it would be easier to record what kind of syntax was used on parsing
/// (e.g. ATX vs Setext heading), this renderer is intended to also work for documents that were
/// created by directly creating `Node`s instead. So in order to support that, it sometimes needs
/// to do a bit more work.
///
/// 移植自 org.commonmark.renderer.markdown.CoreMarkdownNodeRenderer
public class CoreMarkdownNodeRenderer: AbstractVisitor, NodeRenderer {

    private let textEscape: AsciiMatcher
    private let textEscapeInHeading: any CharMatcher
    private let linkDestinationNeedsAngleBrackets: any CharMatcher =
        AsciiMatcher.builder().c(" ").c("(").c(")").c("<").c(">").c("\n").c("\\").build()
    private let linkDestinationEscapeInAngleBrackets: any CharMatcher =
        AsciiMatcher.builder().c("<").c(">").c("\n").c("\\").build()
    private let linkTitleEscapeInQuotes: any CharMatcher =
        AsciiMatcher.builder().c("\"").c("\n").c("\\").build()

    /// Java: "^([0-9]{1,9})([.)])"
    private let orderedListMarkerPattern = try! NSRegularExpression(pattern: "^([0-9]{1,9})([.)])")

    let context: any MarkdownNodeRendererContext
    private let writer: MarkdownWriter

    /// If we're currently within a `BulletList` or `OrderedList`, this keeps the context of that
    /// list. It has a parent field so that it can represent a stack (for nested lists).
    private var listHolder: ListHolder?

    public init(_ context: any MarkdownNodeRendererContext) {
        self.context = context
        self.writer = context.writer

        textEscape =
            AsciiMatcher.builder()
            .anyOf("[]<>`*_&\n\\")
            .anyOf(context.specialCharacters)
            .build()
        textEscapeInHeading = AsciiMatcher.builder(textEscape).anyOf("#").build()
    }

    public var nodeTypes: [Node.Type] {
        [
            BlockQuote.self,
            BulletList.self,
            Code.self,
            Document.self,
            Emphasis.self,
            FencedCodeBlock.self,
            HardLineBreak.self,
            Heading.self,
            HtmlBlock.self,
            HtmlInline.self,
            Image.self,
            IndentedCodeBlock.self,
            Link.self,
            ListItem.self,
            OrderedList.self,
            Paragraph.self,
            SoftLineBreak.self,
            StrongEmphasis.self,
            Text.self,
            ThematicBreak.self,
        ]
    }

    public func render(_ node: Node) {
        node.accept(self)
    }

    public override func visit(_ document: Document) {
        // No rendering itself
        visitChildren(document)
        writer.line()
    }

    public override func visit(_ thematicBreak: ThematicBreak) {
        var literal = thematicBreak.literal
        if literal == nil {
            // Let's use ___ as it doesn't introduce ambiguity with * or - list item markers
            literal = "___"
        }
        writer.raw(literal!)
        writer.block()
    }

    public override func visit(_ heading: Heading) {
        if heading.level <= 2 {
            let lineBreakVisitor = LineBreakVisitor()
            heading.accept(lineBreakVisitor)
            let isMultipleLines = lineBreakVisitor.hasLineBreak

            if isMultipleLines {
                // Setext headings: Can have multiple lines, but only level 1 or 2
                visitChildren(heading)
                writer.line()
                if heading.level == 1 {
                    // Note that it would be nice to match the length of the contents instead of
                    // just using 3, but that's not easy.
                    writer.raw("===")
                } else {
                    writer.raw("---")
                }
                writer.block()
                return
            }
        }

        // ATX headings: Can't have multiple lines, but up to level 6.
        for _ in 0..<heading.level {
            writer.raw("#")
        }
        writer.raw(" ")
        visitChildren(heading)

        writer.block()
    }

    public override func visit(_ indentedCodeBlock: IndentedCodeBlock) {
        let literal = indentedCodeBlock.literal ?? ""
        // We need to respect line prefixes which is why we need to write it line by line (e.g. an
        // indented code block within a block quote)
        writer.writePrefix("    ")
        writer.pushPrefix("    ")
        let lines = CoreMarkdownNodeRenderer.getLines(literal)
        for (i, line) in lines.enumerated() {
            writer.raw(line)
            if i != lines.count - 1 {
                writer.line()
            }
        }
        writer.popPrefix()
        writer.block()
    }

    public override func visit(_ codeBlock: FencedCodeBlock) {
        let literal = codeBlock.literal ?? ""
        let fenceChar = codeBlock.fenceCharacter ?? "`"
        let openingFenceLength: Int
        if let opening = codeBlock.openingFenceLength {
            // If we have a known fence length, use it
            openingFenceLength = opening
        } else {
            // Otherwise, calculate the closing fence length pessimistically, e.g. if the code
            // block itself contains a line with ```, we need to use a fence of length 4. If ```
            // occurs with non-whitespace characters on a line, we technically don't need a
            // longer fence, but it's not incorrect to do so.
            let fenceCharsInLiteral = CoreMarkdownNodeRenderer.findMaxRunLength(fenceChar, literal)
            openingFenceLength = max(fenceCharsInLiteral + 1, 3)
        }
        let closingFenceLength = codeBlock.closingFenceLength ?? openingFenceLength

        let openingFence = String(repeating: fenceChar, count: openingFenceLength)
        let closingFence = String(repeating: fenceChar, count: closingFenceLength)
        let indent = codeBlock.fenceIndent

        if indent > 0 {
            let indentPrefix = String(repeating: " ", count: indent)
            writer.writePrefix(indentPrefix)
            writer.pushPrefix(indentPrefix)
        }

        writer.raw(openingFence)
        if let info = codeBlock.info {
            writer.raw(info)
        }
        writer.line()
        if !literal.isEmpty {
            let lines = CoreMarkdownNodeRenderer.getLines(literal)
            for line in lines {
                writer.raw(line)
                writer.line()
            }
        }
        writer.raw(closingFence)
        if indent > 0 {
            writer.popPrefix()
        }
        writer.block()
    }

    public override func visit(_ htmlBlock: HtmlBlock) {
        let lines = CoreMarkdownNodeRenderer.getLines(htmlBlock.literal ?? "")
        for (i, line) in lines.enumerated() {
            writer.raw(line)
            if i != lines.count - 1 {
                writer.line()
            }
        }
        writer.block()
    }

    public override func visit(_ paragraph: Paragraph) {
        visitChildren(paragraph)
        writer.block()
    }

    public override func visit(_ blockQuote: BlockQuote) {
        writer.writePrefix("> ")
        writer.pushPrefix("> ")
        visitChildren(blockQuote)
        writer.popPrefix()
        writer.block()
    }

    public override func visit(_ bulletList: BulletList) {
        writer.pushTight(bulletList.tight)
        listHolder = BulletListHolder(listHolder, bulletList)
        visitChildren(bulletList)
        listHolder = listHolder!.parent
        writer.popTight()
        writer.block()
    }

    public override func visit(_ orderedList: OrderedList) {
        writer.pushTight(orderedList.tight)
        listHolder = OrderedListHolder(listHolder, orderedList)
        visitChildren(orderedList)
        listHolder = listHolder!.parent
        writer.popTight()
        writer.block()
    }

    public override func visit(_ listItem: ListItem) {
        let markerIndent = listItem.markerIndent ?? 0
        let marker: String
        if let bulletListHolder = listHolder as? BulletListHolder {
            marker = String(repeating: " ", count: markerIndent) + bulletListHolder.marker
        } else if let orderedListHolder = listHolder as? OrderedListHolder {
            marker =
                String(repeating: " ", count: markerIndent)
                + "\(orderedListHolder.number)" + orderedListHolder.delimiter
            orderedListHolder.number += 1
        } else {
            // 偏差说明:Java 此处抛 IllegalStateException;Swift 的 precondition 不可捕获,
            // 对手工构造的 AST(孤儿 ListItem)过于激进,回退为 bullet marker 渲染。
            marker = String(repeating: " ", count: markerIndent) + "-"
        }
        let contentIndent = listItem.contentIndent
        let spaces =
            contentIndent != nil
            ? String(repeating: " ", count: max(contentIndent! - marker.utf16Count, 1))
            : " "
        writer.writePrefix(marker)
        writer.writePrefix(spaces)
        writer.pushPrefix(String(repeating: " ", count: marker.utf16Count + spaces.utf16Count))

        if listItem.firstChild == nil {
            // Empty list item
            writer.block()
        } else {
            visitChildren(listItem)
        }

        writer.popPrefix()
    }

    public override func visit(_ code: Code) {
        let literal = code.literal ?? ""
        // If the literal includes backticks, we can surround them by using one more backtick.
        let backticks = CoreMarkdownNodeRenderer.findMaxRunLength("`", literal)
        for _ in 0..<(backticks + 1) {
            writer.raw("`")
        }
        // If the literal starts or ends with a backtick, surround it with a single space.
        // If it starts and ends with a space (but is not only spaces), add an additional space
        // (otherwise they would get removed on parsing).
        let addSpace =
            literal.hasPrefix("`")
            || literal.hasSuffix("`")
            || (literal.hasPrefix(" ") && literal.hasSuffix(" ") && Characters.hasNonSpace(literal))
        if addSpace {
            writer.raw(" ")
        }
        writer.raw(literal)
        if addSpace {
            writer.raw(" ")
        }
        for _ in 0..<(backticks + 1) {
            writer.raw("`")
        }
    }

    public override func visit(_ emphasis: Emphasis) {
        var delimiter = emphasis.openingDelimiter
        // Use delimiter that was parsed if available
        if delimiter == nil {
            // When emphasis is nested, a different delimiter needs to be used
            delimiter = writer.lastWrittenChar == "*" ? "_" : "*"
        }
        writer.raw(delimiter!)
        super.visit(emphasis)
        writer.raw(delimiter!)
    }

    public override func visit(_ strongEmphasis: StrongEmphasis) {
        writer.raw("**")
        super.visit(strongEmphasis)
        writer.raw("**")
    }

    public override func visit(_ link: Link) {
        writeLinkLike(link.title, link.destination, link, "[")
    }

    public override func visit(_ image: Image) {
        writeLinkLike(image.title, image.destination, image, "![")
    }

    public override func visit(_ htmlInline: HtmlInline) {
        writer.raw(htmlInline.literal ?? "")
    }

    public override func visit(_ hardLineBreak: HardLineBreak) {
        writer.raw("  ")
        writer.line()
    }

    public override func visit(_ softLineBreak: SoftLineBreak) {
        writer.line()
    }

    public override func visit(_ text: Text) {
        // Text is tricky. In Markdown special characters (`-`, `#` etc.) can be escaped (`\-`,
        // `\#` etc.) so that they're parsed as plain text. Currently, whether a character was
        // escaped or not is not recorded in the Node, so here we don't know. If we just wrote out
        // those characters unescaped, the resulting Markdown would change meaning (turn into a
        // list item, heading, etc.).
        //
        // You might say "Why not store that in the Node when parsing", but that wouldn't work for
        // the use case where nodes are constructed directly instead of via parsing. This renderer
        // needs to work for that too.
        //
        // So currently, when in doubt, we escape. For special characters only occurring at the
        // beginning of a line, we only escape them then (we wouldn't want to escape every `.` for
        // example).
        var literal = text.literal ?? ""
        if writer.isAtLineStart && !literal.isEmpty {
            let c = literal.charAt(0)
            switch c {
            case "-", "+":
                // Would be ambiguous with a bullet list marker, escape
                // (`+` 同样是合法 bullet marker;Java 原版漏了 `+`,此处超越上游修复,
                // 见 MarkdownRendererTests.testEscaping)
                writer.raw("\\" + String(c))
                literal = literal.utf16Substring(from: 1, to: literal.utf16Count)
            case "#":
                // Would be ambiguous with an ATX heading, escape
                writer.raw("\\#")
                literal = literal.utf16Substring(from: 1, to: literal.utf16Count)
            case "=":
                // Would be ambiguous with a Setext heading, escape unless it's the first line in
                // the block
                if text.previous != nil {
                    writer.raw("\\=")
                    literal = literal.utf16Substring(from: 1, to: literal.utf16Count)
                }
            case "0", "1", "2", "3", "4", "5", "6", "7", "8", "9":
                // Check for ordered list marker
                let range = NSRange(location: 0, length: literal.utf16Count)
                if let m = orderedListMarkerPattern.firstMatch(in: literal, range: range) {
                    let group1 = literal.utf16Substring(
                        from: m.range(at: 1).location, to: NSMaxRange(m.range(at: 1)))
                    let group2 = literal.utf16Substring(
                        from: m.range(at: 2).location, to: NSMaxRange(m.range(at: 2)))
                    writer.raw(group1)
                    writer.raw("\\" + group2)
                    literal = literal.utf16Substring(from: NSMaxRange(m.range), to: literal.utf16Count)
                }
            case "\t":
                writer.raw("&#9;")
                literal = literal.utf16Substring(from: 1, to: literal.utf16Count)
            case " ":
                writer.raw("&#32;")
                literal = literal.utf16Substring(from: 1, to: literal.utf16Count)
            default:
                break
            }
        }

        let escape = text.parent is Heading ? textEscapeInHeading : textEscape

        if literal.hasSuffix("!") && text.next is Link {
            // If we wrote the `!` unescaped, it would turn the link into an image instead.
            writer.text(literal.utf16Substring(from: 0, to: literal.utf16Count - 1), escape)
            writer.raw("\\!")
        } else {
            writer.text(literal, escape)
        }
    }

    public override func visitChildren(_ parent: Node) {
        var node = parent.firstChild
        while let current = node {
            let next = current.next
            context.render(current)
            node = next
        }
    }

    private static func findMaxRunLength(_ needle: String, _ s: String) -> Int {
        let hay = Array(s.utf16)
        let ndl = Array(needle.utf16)
        var maxRunLength = 0
        var pos = 0
        while pos < hay.count {
            guard let found = indexOf(ndl, hay, pos) else {
                return maxRunLength
            }
            pos = found
            var runLength = 0
            repeat {
                pos += ndl.count
                runLength += 1
            } while startsWith(ndl, hay, pos)
            maxRunLength = max(runLength, maxRunLength)
        }
        return maxRunLength
    }

    /// 在 UTF-16 码元数组中查找子序列(等价 Java indexOf(needle, pos))
    private static func indexOf(_ needle: [UInt16], _ haystack: [UInt16], _ from: Int) -> Int? {
        if needle.isEmpty { return from <= haystack.count ? from : nil }
        guard from <= haystack.count - needle.count else { return nil }
        if needle.count == 1 {
            for i in from...(haystack.count - 1) {
                if haystack[i] == needle[0] { return i }
            }
            return nil
        }
        for i in from...(haystack.count - needle.count) {
            if Array(haystack[i..<(i + needle.count)]) == needle {
                return i
            }
        }
        return nil
    }

    /// 等价 Java `s.startsWith(needle, pos)`
    private static func startsWith(_ needle: [UInt16], _ haystack: [UInt16], _ pos: Int) -> Bool {
        guard pos >= 0, pos + needle.count <= haystack.count else { return false }
        for (i, unit) in needle.enumerated() {
            if haystack[pos + i] != unit { return false }
        }
        return true
    }

    private static func contains(_ s: String, _ charMatcher: any CharMatcher) -> Bool {
        for i in 0..<s.utf16Count {
            if charMatcher.matches(s.charAt(i)) {
                return true
            }
        }
        return false
    }

    private static func getLines(_ literal: String) -> [String] {
        // components(separatedBy:) 保留尾部空串(等价 Java split("\n", -1));
        // 最后一个空串对应结尾的 \n(行终止符而非分隔符),去掉
        var parts = literal.components(separatedBy: "\n")
        if parts.last?.isEmpty == true {
            parts.removeLast()
        }
        return parts
    }

    private func writeLinkLike(_ title: String?, _ destination: String?, _ node: Node, _ opener: String) {
        let destination = destination ?? ""
        writer.raw(opener)
        visitChildren(node)
        writer.raw("]")
        writer.raw("(")
        if CoreMarkdownNodeRenderer.contains(destination, linkDestinationNeedsAngleBrackets) {
            writer.raw("<")
            writer.text(destination, linkDestinationEscapeInAngleBrackets)
            writer.raw(">")
        } else {
            writer.raw(destination)
        }
        if let title = title {
            writer.raw(" ")
            writer.raw("\"")
            writer.text(title, linkTitleEscapeInQuotes)
            writer.raw("\"")
        }
        writer.raw(")")
    }

    class ListHolder {
        let parent: ListHolder?

        init(_ parent: ListHolder?) {
            self.parent = parent
        }
    }

    final class BulletListHolder: ListHolder {
        let marker: String

        init(_ parent: ListHolder?, _ bulletList: BulletList) {
            self.marker = bulletList.marker ?? "-"
            super.init(parent)
        }
    }

    final class OrderedListHolder: ListHolder {
        let delimiter: String
        var number: Int

        init(_ parent: ListHolder?, _ orderedList: OrderedList) {
            self.delimiter = orderedList.markerDelimiter ?? "."
            self.number = orderedList.markerStartNumber ?? 1
            super.init(parent)
        }
    }

    /// Visits nodes to check if there are any soft or hard line breaks.
    private final class LineBreakVisitor: AbstractVisitor {
        private(set) var hasLineBreak = false

        override func visit(_ softLineBreak: SoftLineBreak) {
            super.visit(softLineBreak)
            hasLineBreak = true
        }

        override func visit(_ hardLineBreak: HardLineBreak) {
            super.visit(hardLineBreak)
            hasLineBreak = true
        }
    }
}
