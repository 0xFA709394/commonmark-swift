/// The node renderer that renders all the core nodes (comes last in the order of node renderers).
///
/// 移植自 org.commonmark.renderer.text.CoreTextContentNodeRenderer
public class CoreTextContentNodeRenderer: AbstractVisitor, NodeRenderer {

    let context: any TextContentNodeRendererContext
    private let textContent: TextContentWriter

    private var listHolder: ListHolder?

    public init(_ context: any TextContentNodeRendererContext) {
        self.context = context
        self.textContent = context.writer
    }

    public var nodeTypes: [Node.Type] {
        [
            Document.self,
            Heading.self,
            Paragraph.self,
            BlockQuote.self,
            BulletList.self,
            FencedCodeBlock.self,
            HtmlBlock.self,
            ThematicBreak.self,
            IndentedCodeBlock.self,
            Link.self,
            ListItem.self,
            OrderedList.self,
            Image.self,
            Emphasis.self,
            StrongEmphasis.self,
            Text.self,
            Code.self,
            HtmlInline.self,
            SoftLineBreak.self,
            HardLineBreak.self,
        ]
    }

    public func render(_ node: Node) {
        node.accept(self)
    }

    public override func visit(_ document: Document) {
        // No rendering itself
        visitChildren(document)
    }

    public override func visit(_ blockQuote: BlockQuote) {
        // LEFT-POINTING DOUBLE ANGLE QUOTATION MARK
        textContent.write("\u{AB}")
        visitChildren(blockQuote)
        textContent.resetBlock()
        // RIGHT-POINTING DOUBLE ANGLE QUOTATION MARK
        textContent.write("\u{BB}")

        textContent.block()
    }

    public override func visit(_ bulletList: BulletList) {
        textContent.pushTight(bulletList.tight)
        listHolder = BulletListHolder(listHolder, bulletList)
        visitChildren(bulletList)
        textContent.popTight()
        textContent.block()
        listHolder = listHolder!.parent
    }

    public override func visit(_ code: Code) {
        textContent.write("\"")
        textContent.write(code.literal ?? "")
        textContent.write("\"")
    }

    public override func visit(_ fencedCodeBlock: FencedCodeBlock) {
        let literal = CoreTextContentNodeRenderer.stripTrailingNewline(fencedCodeBlock.literal ?? "")
        if stripNewlines() {
            textContent.writeStripped(literal)
        } else {
            textContent.write(literal)
        }
        textContent.block()
    }

    public override func visit(_ hardLineBreak: HardLineBreak) {
        if stripNewlines() {
            textContent.whitespace()
        } else {
            textContent.line()
        }
    }

    public override func visit(_ heading: Heading) {
        visitChildren(heading)
        if stripNewlines() {
            textContent.write(": ")
        } else {
            textContent.block()
        }
    }

    public override func visit(_ thematicBreak: ThematicBreak) {
        if !stripNewlines() {
            textContent.write("***")
        }
        textContent.block()
    }

    public override func visit(_ htmlInline: HtmlInline) {
        writeText(htmlInline.literal ?? "")
    }

    public override func visit(_ htmlBlock: HtmlBlock) {
        writeText(htmlBlock.literal ?? "")
    }

    public override func visit(_ image: Image) {
        writeLink(image, image.title, image.destination)
    }

    public override func visit(_ indentedCodeBlock: IndentedCodeBlock) {
        let literal = CoreTextContentNodeRenderer.stripTrailingNewline(indentedCodeBlock.literal ?? "")
        if stripNewlines() {
            textContent.writeStripped(literal)
        } else {
            textContent.write(literal)
        }
        textContent.block()
    }

    public override func visit(_ link: Link) {
        writeLink(link, link.title, link.destination)
    }

    public override func visit(_ listItem: ListItem) {
        if let orderedListHolder = listHolder as? OrderedListHolder {
            let marker = "\(orderedListHolder.counter)" + orderedListHolder.delimiter
            let spaces = " "
            textContent.write(marker)
            textContent.write(spaces)
            textContent.pushPrefix(String(repeating: " ", count: marker.utf16Count + spaces.utf16Count))
            visitChildren(listItem)
            textContent.block()
            textContent.popPrefix()
            orderedListHolder.increaseCounter()
        } else if let bulletListHolder = listHolder as? BulletListHolder {
            if !stripNewlines() {
                let marker = bulletListHolder.marker
                let spaces = " "
                textContent.write(marker)
                textContent.write(spaces)
                textContent.pushPrefix(String(repeating: " ", count: marker.utf16Count + spaces.utf16Count))
            }
            visitChildren(listItem)
            textContent.block()
            if !stripNewlines() {
                textContent.popPrefix()
            }
        } else {
            // 孤儿 ListItem(不在任何 ListBlock 之下):无 marker 可用。
            // 偏差说明:Java 静默丢弃子内容;此处渲染子节点,与"不丢内容"原则一致。
            visitChildren(listItem)
            textContent.block()
        }
    }

    public override func visit(_ orderedList: OrderedList) {
        textContent.pushTight(orderedList.tight)
        listHolder = OrderedListHolder(listHolder, orderedList)
        visitChildren(orderedList)
        textContent.popTight()
        textContent.block()
        listHolder = listHolder!.parent
    }

    public override func visit(_ paragraph: Paragraph) {
        visitChildren(paragraph)
        textContent.block()
    }

    public override func visit(_ softLineBreak: SoftLineBreak) {
        if stripNewlines() {
            textContent.whitespace()
        } else {
            textContent.line()
        }
    }

    public override func visit(_ text: Text) {
        writeText(text.literal ?? "")
    }

    public override func visitChildren(_ parent: Node) {
        var node = parent.firstChild
        while let current = node {
            let next = current.next
            context.render(current)
            node = next
        }
    }

    private func writeText(_ text: String) {
        if stripNewlines() {
            textContent.writeStripped(text)
        } else {
            textContent.write(text)
        }
    }

    private func writeLink(_ node: Node, _ title: String?, _ destination: String?) {
        let hasChild = node.firstChild != nil
        let hasTitle = title != nil && title != destination
        let hasDestination = destination != nil && !destination!.isEmpty

        if hasChild {
            textContent.write("\"")
            visitChildren(node)
            textContent.write("\"")
            if hasTitle || hasDestination {
                textContent.whitespace()
                textContent.write("(")
            }
        }

        if hasTitle {
            textContent.write(title!)
            if hasDestination {
                textContent.colon()
                textContent.whitespace()
            }
        }

        if hasDestination {
            textContent.write(destination!)
        }

        if hasChild && (hasTitle || hasDestination) {
            textContent.write(")")
        }
    }

    private func stripNewlines() -> Bool {
        context.lineBreakRendering == .strip
    }

    private static func stripTrailingNewline(_ s: String) -> String {
        if s.hasSuffix("\n") {
            return s.utf16Substring(from: 0, to: s.utf16Count - 1)
        } else {
            return s
        }
    }

    class ListHolder {
        let parent: ListHolder?

        init(_ parent: ListHolder?) {
            self.parent = parent
        }
    }

    final class BulletListHolder: ListHolder {
        let marker: String

        init(_ parent: ListHolder?, _ list: BulletList) {
            self.marker = list.marker ?? ""
            super.init(parent)
        }
    }

    final class OrderedListHolder: ListHolder {
        let delimiter: String
        private(set) var counter: Int

        init(_ parent: ListHolder?, _ list: OrderedList) {
            self.delimiter = list.markerDelimiter ?? "."
            self.counter = list.markerStartNumber ?? 1
            super.init(parent)
        }

        func increaseCounter() {
            counter += 1
        }
    }
}
