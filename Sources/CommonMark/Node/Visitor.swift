/// Node visitor.
///
/// 移植自 org.commonmark.node.Visitor。
/// 全部 visit 方法为协议要求(保证动态分发),协议扩展提供默认实现(等价
/// Java 的 AbstractVisitor);实现者只需重写关心的方法。
public protocol Visitor {
    func visit(_ blockQuote: BlockQuote)
    func visit(_ bulletList: BulletList)
    func visit(_ code: Code)
    func visit(_ document: Document)
    func visit(_ emphasis: Emphasis)
    func visit(_ fencedCodeBlock: FencedCodeBlock)
    func visit(_ hardLineBreak: HardLineBreak)
    func visit(_ heading: Heading)
    func visit(_ thematicBreak: ThematicBreak)
    func visit(_ htmlInline: HtmlInline)
    func visit(_ htmlBlock: HtmlBlock)
    func visit(_ image: Image)
    func visit(_ indentedCodeBlock: IndentedCodeBlock)
    func visit(_ link: Link)
    func visit(_ listItem: ListItem)
    func visit(_ orderedList: OrderedList)
    func visit(_ paragraph: Paragraph)
    func visit(_ softLineBreak: SoftLineBreak)
    func visit(_ strongEmphasis: StrongEmphasis)
    func visit(_ text: Text)
    func visit(_ linkReferenceDefinition: LinkReferenceDefinition)
    func visit(_ customBlock: CustomBlock)
    func visit(_ customNode: CustomNode)
}

extension Visitor {
    public func visit(_ blockQuote: BlockQuote) { visitChildren(blockQuote) }
    public func visit(_ bulletList: BulletList) { visitChildren(bulletList) }
    public func visit(_ code: Code) { visitChildren(code) }
    public func visit(_ document: Document) { visitChildren(document) }
    public func visit(_ emphasis: Emphasis) { visitChildren(emphasis) }
    public func visit(_ fencedCodeBlock: FencedCodeBlock) { visitChildren(fencedCodeBlock) }
    public func visit(_ hardLineBreak: HardLineBreak) { visitChildren(hardLineBreak) }
    public func visit(_ heading: Heading) { visitChildren(heading) }
    public func visit(_ thematicBreak: ThematicBreak) { visitChildren(thematicBreak) }
    public func visit(_ htmlInline: HtmlInline) { visitChildren(htmlInline) }
    public func visit(_ htmlBlock: HtmlBlock) { visitChildren(htmlBlock) }
    public func visit(_ image: Image) { visitChildren(image) }
    public func visit(_ indentedCodeBlock: IndentedCodeBlock) { visitChildren(indentedCodeBlock) }
    public func visit(_ link: Link) { visitChildren(link) }
    public func visit(_ listItem: ListItem) { visitChildren(listItem) }
    public func visit(_ orderedList: OrderedList) { visitChildren(orderedList) }
    public func visit(_ paragraph: Paragraph) { visitChildren(paragraph) }
    public func visit(_ softLineBreak: SoftLineBreak) { visitChildren(softLineBreak) }
    public func visit(_ strongEmphasis: StrongEmphasis) { visitChildren(strongEmphasis) }
    public func visit(_ text: Text) { visitChildren(text) }
    public func visit(_ linkReferenceDefinition: LinkReferenceDefinition) { visitChildren(linkReferenceDefinition) }
    public func visit(_ customBlock: CustomBlock) { visitChildren(customBlock) }
    public func visit(_ customNode: CustomNode) { visitChildren(customNode) }

    /// Visit the child nodes(等价 Java AbstractVisitor.visitChildren)。
    ///
    /// - Parameter parent: the parent node whose children should be visited
    public func visitChildren(_ parent: Node) {
        var node = parent.firstChild
        while let current = node {
            // A subclass of this visitor might modify the node, resulting in next returning a
            // different node or no node after visiting it. So get the next node before visiting.
            let next = current.next
            current.accept(self)
            node = next
        }
    }
}
