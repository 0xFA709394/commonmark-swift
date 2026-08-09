/// Abstract visitor that visits all children by default.
///
/// Can be used to only process certain nodes. If you override a method and want visiting to
/// descend into children, call `visitChildren`.
///
/// 移植自 org.commonmark.node.AbstractVisitor。Swift 中亦可直接让 struct/class 遵循
/// `Visitor` 协议(默认实现在协议扩展中);本类为 Java 风格的子类化入口。
open class AbstractVisitor: Visitor {
    public init() {}

    open func visit(_ blockQuote: BlockQuote) { visitChildren(blockQuote) }
    open func visit(_ bulletList: BulletList) { visitChildren(bulletList) }
    open func visit(_ code: Code) { visitChildren(code) }
    open func visit(_ document: Document) { visitChildren(document) }
    open func visit(_ emphasis: Emphasis) { visitChildren(emphasis) }
    open func visit(_ fencedCodeBlock: FencedCodeBlock) { visitChildren(fencedCodeBlock) }
    open func visit(_ hardLineBreak: HardLineBreak) { visitChildren(hardLineBreak) }
    open func visit(_ heading: Heading) { visitChildren(heading) }
    open func visit(_ thematicBreak: ThematicBreak) { visitChildren(thematicBreak) }
    open func visit(_ htmlInline: HtmlInline) { visitChildren(htmlInline) }
    open func visit(_ htmlBlock: HtmlBlock) { visitChildren(htmlBlock) }
    open func visit(_ image: Image) { visitChildren(image) }
    open func visit(_ indentedCodeBlock: IndentedCodeBlock) { visitChildren(indentedCodeBlock) }
    open func visit(_ link: Link) { visitChildren(link) }
    open func visit(_ listItem: ListItem) { visitChildren(listItem) }
    open func visit(_ orderedList: OrderedList) { visitChildren(orderedList) }
    open func visit(_ paragraph: Paragraph) { visitChildren(paragraph) }
    open func visit(_ softLineBreak: SoftLineBreak) { visitChildren(softLineBreak) }
    open func visit(_ strongEmphasis: StrongEmphasis) { visitChildren(strongEmphasis) }
    open func visit(_ text: Text) { visitChildren(text) }
    open func visit(_ linkReferenceDefinition: LinkReferenceDefinition) { visitChildren(linkReferenceDefinition) }
    open func visit(_ customBlock: CustomBlock) { visitChildren(customBlock) }
    open func visit(_ customNode: CustomNode) { visitChildren(customNode) }

    /// 类内的 open 版本(遮蔽协议扩展的同名方法),保证子类重写后
    /// 经 visit 方法调用时走类动态分发(CoreHtmlNodeRenderer 依赖此机制)。
    open func visitChildren(_ parent: Node) {
        var node = parent.firstChild
        while let current = node {
            let next = current.next
            current.accept(self)
            node = next
        }
    }
}
