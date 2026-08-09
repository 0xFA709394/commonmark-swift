/// The node renderer that renders all the core nodes (comes last in the order of node renderers).
///
/// 移植自 org.commonmark.renderer.html.CoreHtmlNodeRenderer
public class CoreHtmlNodeRenderer: AbstractVisitor, NodeRenderer {

    let context: any HtmlNodeRendererContext
    private let html: HtmlWriter

    public init(_ context: any HtmlNodeRendererContext) {
        self.context = context
        self.html = context.writer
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

    public override func visit(_ heading: Heading) {
        let htag = "h\(heading.level)"
        html.line()
        html.tag(htag, getAttrs(heading, htag))
        visitChildren(heading)
        html.tag("/" + htag)
        html.line()
    }

    public override func visit(_ paragraph: Paragraph) {
        let omitP =
            isInTightList(paragraph)
            || (context.shouldOmitSingleParagraphP
                && paragraph.parent is Document
                && paragraph.previous == nil
                && paragraph.next == nil)
        if !omitP {
            html.line()
            html.tag("p", getAttrs(paragraph, "p"))
        }
        visitChildren(paragraph)
        if !omitP {
            html.tag("/p")
            html.line()
        }
    }

    public override func visit(_ blockQuote: BlockQuote) {
        html.line()
        html.tag("blockquote", getAttrs(blockQuote, "blockquote"))
        html.line()
        visitChildren(blockQuote)
        html.line()
        html.tag("/blockquote")
        html.line()
    }

    public override func visit(_ bulletList: BulletList) {
        renderListBlock(bulletList, "ul", getAttrs(bulletList, "ul"))
    }

    public override func visit(_ fencedCodeBlock: FencedCodeBlock) {
        let literal = fencedCodeBlock.literal ?? ""
        let attributes = OrderedMap()
        if let info = fencedCodeBlock.info, !info.isEmpty {
            let space = info.firstIndex(of: " ")
            let language: String
            if space == nil {
                language = info
            } else {
                language = String(info[info.startIndex..<space!])
            }
            attributes.put("class", "language-" + language)
        }
        renderCodeBlock(literal, fencedCodeBlock, attributes)
    }

    public override func visit(_ htmlBlock: HtmlBlock) {
        html.line()
        if context.shouldEscapeHtml {
            html.tag("p", getAttrs(htmlBlock, "p"))
            html.text(htmlBlock.literal ?? "")
            html.tag("/p")
        } else {
            html.raw(htmlBlock.literal ?? "")
        }
        html.line()
    }

    public override func visit(_ thematicBreak: ThematicBreak) {
        html.line()
        html.tag("hr", getAttrs(thematicBreak, "hr"), true)
        html.line()
    }

    public override func visit(_ indentedCodeBlock: IndentedCodeBlock) {
        renderCodeBlock(indentedCodeBlock.literal ?? "", indentedCodeBlock, OrderedMap())
    }

    public override func visit(_ link: Link) {
        let attrs = OrderedMap()
        var url = link.destination

        if context.shouldSanitizeUrls {
            url = url.map { context.urlSanitizer.sanitizeLinkUrl($0) }
            attrs.put("rel", "nofollow")
        }

        url = url.map { context.encodeUrl($0) }
        attrs.put("href", url)
        if let title = link.title {
            attrs.put("title", title)
        }
        html.tag("a", getAttrs(link, "a", attrs))
        visitChildren(link)
        html.tag("/a")
    }

    public override func visit(_ listItem: ListItem) {
        html.tag("li", getAttrs(listItem, "li"))
        visitChildren(listItem)
        html.tag("/li")
        html.line()
    }

    public override func visit(_ orderedList: OrderedList) {
        let start = orderedList.markerStartNumber ?? 1
        let attrs = OrderedMap()
        if start != 1 {
            attrs.put("start", String(start))
        }
        renderListBlock(orderedList, "ol", getAttrs(orderedList, "ol", attrs))
    }

    public override func visit(_ image: Image) {
        let url = image.destination

        let altTextVisitor = AltTextVisitor()
        image.accept(altTextVisitor)
        let altText = altTextVisitor.altText

        let attrs = OrderedMap()
        var finalUrl = url
        if context.shouldSanitizeUrls {
            finalUrl = finalUrl.map { context.urlSanitizer.sanitizeImageUrl($0) }
        }

        attrs.put("src", finalUrl.map { context.encodeUrl($0) })
        attrs.put("alt", altText)
        if let title = image.title {
            attrs.put("title", title)
        }

        html.tag("img", getAttrs(image, "img", attrs), true)
    }

    public override func visit(_ emphasis: Emphasis) {
        html.tag("em", getAttrs(emphasis, "em"))
        visitChildren(emphasis)
        html.tag("/em")
    }

    public override func visit(_ strongEmphasis: StrongEmphasis) {
        html.tag("strong", getAttrs(strongEmphasis, "strong"))
        visitChildren(strongEmphasis)
        html.tag("/strong")
    }

    public override func visit(_ text: Text) {
        html.text(text.literal ?? "")
    }

    public override func visit(_ code: Code) {
        html.tag("code", getAttrs(code, "code"))
        html.text(code.literal ?? "")
        html.tag("/code")
    }

    public override func visit(_ htmlInline: HtmlInline) {
        if context.shouldEscapeHtml {
            html.text(htmlInline.literal ?? "")
        } else {
            html.raw(htmlInline.literal ?? "")
        }
    }

    public override func visit(_ softLineBreak: SoftLineBreak) {
        html.raw(context.softbreak)
    }

    public override func visit(_ hardLineBreak: HardLineBreak) {
        html.tag("br", getAttrs(hardLineBreak, "br"), true)
        html.line()
    }

    public override func visitChildren(_ parent: Node) {
        var node = parent.firstChild
        while let current = node {
            let next = current.next
            context.render(current)
            node = next
        }
    }

    private func renderCodeBlock(_ literal: String, _ node: Node, _ attributes: OrderedMap) {
        html.line()
        html.tag("pre", getAttrs(node, "pre"))
        html.tag("code", getAttrs(node, "code", attributes))
        html.text(literal)
        html.tag("/code")
        html.tag("/pre")
        html.line()
    }

    private func renderListBlock(_ listBlock: ListBlock, _ tagName: String, _ attributes: OrderedMap) {
        html.line()
        html.tag(tagName, attributes)
        html.line()
        visitChildren(listBlock)
        html.line()
        html.tag("/" + tagName)
        html.line()
    }

    private func isInTightList(_ paragraph: Paragraph) -> Bool {
        if let parent = paragraph.parent {
            if let gramps = parent.parent as? ListBlock {
                return gramps.tight
            }
        }
        return false
    }

    private func getAttrs(_ node: Node, _ tagName: String) -> OrderedMap {
        getAttrs(node, tagName, OrderedMap())
    }

    private func getAttrs(_ node: Node, _ tagName: String, _ defaultAttributes: OrderedMap) -> OrderedMap {
        context.extendAttributes(node, tagName, defaultAttributes)
    }

    private final class AltTextVisitor: AbstractVisitor {

        private var sb = ""

        var altText: String { sb }

        override func visit(_ text: Text) {
            sb.append(text.literal ?? "")
        }

        override func visit(_ code: Code) {
            sb.append(code.literal ?? "")
        }

        override func visit(_ softLineBreak: SoftLineBreak) {
            sb.append("\n")
        }

        override func visit(_ hardLineBreak: HardLineBreak) {
            sb.append("\n")
        }
    }
}
