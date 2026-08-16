#if !COCOAPODS
import CommonMark
#endif

/// HTML rendering for footnotes.
///
/// Aims to match the rendering of cmark-gfm (which is slightly different from GitHub's when it
/// comes to class attributes, not sure why).
///
/// Some notes on how rendering works:
///
/// - Footnotes are numbered according to the order of references, starting at 1
/// - Definitions are rendered at the end of the document, regardless of where the definition was
///   in the source
/// - Definitions are ordered by number
/// - Definitions have links back to their references (one or more)
///
/// Nested footnotes: see Java 原版类注释(BFS 发现所有被引用的定义后再渲染)。
///
/// 移植自 org.commonmark.ext.footnotes.internal.FootnoteHtmlNodeRenderer
final class FootnoteHtmlNodeRenderer: NodeRenderer {

    private let html: HtmlWriter
    private let context: any HtmlNodeRendererContext

    /// All definitions (even potentially unused ones), for looking up references
    private var definitionMap: DefinitionMap<FootnoteDefinition>!

    /// Definitions that were referenced, in order in which they should be rendered.
    /// (键为节点身份;对应 Java LinkedHashMap<Node, ReferencedDefinition>)
    private var referencedDefinitions: [ObjectIdentifier: ReferencedDefinition] = [:]
    private var referencedDefinitionsOrder: [Node] = []

    /// Information about references that should be rendered as footnotes. This doesn't contain
    /// all references, just the ones from inside definitions.
    /// (键为节点身份;对应 Java HashMap<Node, ReferenceInfo>)
    private var references: [ObjectIdentifier: ReferenceInfo] = [:]

    init(_ context: any HtmlNodeRendererContext) {
        self.html = context.writer
        self.context = context
    }

    var nodeTypes: [Node.Type] {
        [FootnoteReference.self, InlineFootnote.self, FootnoteDefinition.self]
    }

    func beforeRoot(_ rootNode: Node) {
        // Collect all definitions first, so we can look them up when encountering a reference
        // later.
        let visitor = DefinitionVisitor()
        rootNode.accept(visitor)
        definitionMap = visitor.definitions
    }

    func render(_ node: Node) {
        if let ref = node as? FootnoteReference {
            // This is called for all references, even ones inside definitions that we render at
            // the end. Inside definitions, we have registered the reference already.
            // Use containsKey because if value is nil, we don't need to try registering again.
            let info =
                references.keys.contains(ObjectIdentifier(ref))
                ? references[ObjectIdentifier(ref)]
                : tryRegisterReference(ref)
            if let info = info {
                renderReference(ref, info)
            } else {
                // A reference without a corresponding definition is rendered as plain text
                html.text("[^\(ref.label)]")
            }
        } else if node is InlineFootnote {
            var info = references[ObjectIdentifier(node)]
            if info == nil {
                info = registerReference(node, nil)
            }
            renderReference(node, info!)
        }
    }

    func afterRoot(_ rootNode: Node) {
        // Now render the referenced definitions if there are any.
        if referencedDefinitionsOrder.isEmpty {
            return
        }

        let firstDef = referencedDefinitionsOrder[0]
        let attrs = OrderedMap()
        attrs.put("class", "footnotes")
        attrs.put("data-footnotes", nil)
        html.tag("section", context.extendAttributes(firstDef, "section", attrs))
        html.line()
        html.tag("ol")
        html.line()

        // Check whether there are any footnotes inside the definitions that we're about to
        // render. For those, we might need to render more definitions. So do a breadth-first
        // search to find all relevant definitions.
        var check = referencedDefinitionsOrder
        while !check.isEmpty {
            let def = check.removeFirst()
            def.accept(
                ShallowReferenceVisitor(def) { node in
                    if let ref = node as? FootnoteReference {
                        if let d = self.definitionMap.get(ref.label) {
                            if self.referencedDefinitions[ObjectIdentifier(d)] == nil {
                                check.append(d)
                            }
                            self.references[ObjectIdentifier(ref)] =
                                self.registerReference(d, d.label)
                        }
                    } else if node is InlineFootnote {
                        check.append(node)
                        self.references[ObjectIdentifier(node)] =
                            self.registerReference(node, nil)
                    }
                })
        }

        for defNode in referencedDefinitionsOrder {
            // This will also render any footnote references inside definitions
            renderDefinition(defNode, referencedDefinitions[ObjectIdentifier(defNode)]!)
        }

        html.tag("/ol")
        html.line()
        html.tag("/section")
        html.line()
    }

    private func tryRegisterReference(_ ref: FootnoteReference) -> ReferenceInfo? {
        guard let def = definitionMap.get(ref.label) else {
            return nil
        }
        return registerReference(def, def.label)
    }

    private func registerReference(_ node: Node, _ label: String?) -> ReferenceInfo {
        // The first referenced definition gets number 1, second one 2, etc.
        let key = ObjectIdentifier(node)
        let referencedDef: ReferencedDefinition
        if let existing = referencedDefinitions[key] {
            referencedDef = existing
        } else {
            let num = referencedDefinitionsOrder.count + 1
            let defKey = definitionKey(label, num)
            referencedDef = ReferencedDefinition(num, defKey)
            referencedDefinitions[key] = referencedDef
            referencedDefinitionsOrder.append(node)
        }
        let definitionNumber = referencedDef.definitionNumber
        // The reference number for that particular definition. E.g. if there's two references
        // for the same definition, the first one is 1, the second one 2, etc. This is needed to
        // give each reference a unique ID so that each reference can get its own backlink from
        // the definition.
        let refNumber = referencedDef.references.count + 1
        let definitionKey = referencedDef.definitionKey
        let id = referenceId(definitionKey, refNumber)
        referencedDef.references.append(id)

        return ReferenceInfo(id, definitionId(definitionKey), definitionNumber)
    }

    private func renderReference(_ node: Node, _ referenceInfo: ReferenceInfo) {
        let supAttrs = OrderedMap()
        supAttrs.put("class", "footnote-ref")
        html.tag("sup", context.extendAttributes(node, "sup", supAttrs))

        let href = "#" + referenceInfo.definitionId
        let attrs = OrderedMap()
        attrs.put("href", href)
        attrs.put("id", referenceInfo.id)
        attrs.put("data-footnote-ref", nil)
        html.tag("a", context.extendAttributes(node, "a", attrs))
        html.raw(String(referenceInfo.definitionNumber))
        html.tag("/a")
        html.tag("/sup")
    }

    private func renderDefinition(_ def: Node, _ referencedDefinition: ReferencedDefinition) {
        let attrs = OrderedMap()
        attrs.put("id", definitionId(referencedDefinition.definitionKey))
        html.tag("li", context.extendAttributes(def, "li", attrs))
        html.line()

        if let lastParagraph = def.lastChild as? Paragraph {
            // Add backlinks into last paragraph before </p>. This is what GFM does.
            var node = def.firstChild
            while node != nil && node !== lastParagraph {
                if node is Paragraph {
                    // Because we're manually rendering the <p> for the last paragraph, do the
                    // same for all other paragraphs for consistency (Paragraph rendering might
                    // be overwritten by a custom renderer).
                    html.tag("p", context.extendAttributes(node!, "p", OrderedMap()))
                    renderChildren(node!)
                    html.tag("/p")
                    html.line()
                } else {
                    context.render(node!)
                }
                node = node!.next
            }

            html.tag("p", context.extendAttributes(lastParagraph, "p", OrderedMap()))
            renderChildren(lastParagraph)
            html.raw(" ")
            renderBackrefs(def, referencedDefinition)
            html.tag("/p")
            html.line()
        } else if def is InlineFootnote {
            html.tag("p", context.extendAttributes(def, "p", OrderedMap()))
            renderChildren(def)
            html.raw(" ")
            renderBackrefs(def, referencedDefinition)
            html.tag("/p")
            html.line()
        } else {
            renderChildren(def)
            html.line()
            renderBackrefs(def, referencedDefinition)
        }

        html.tag("/li")
        html.line()
    }

    private func renderBackrefs(_ def: Node, _ referencedDefinition: ReferencedDefinition) {
        let refs = referencedDefinition.references
        for i in 0..<refs.count {
            let ref = refs[i]
            let refNumber = i + 1
            let idx =
                "\(referencedDefinition.definitionNumber)" + (refNumber > 1 ? "-\(refNumber)" : "")

            let attrs = OrderedMap()
            attrs.put("href", "#" + ref)
            attrs.put("class", "footnote-backref")
            attrs.put("data-footnote-backref", nil)
            attrs.put("data-footnote-backref-idx", idx)
            attrs.put("aria-label", "Back to reference " + idx)
            html.tag("a", context.extendAttributes(def, "a", attrs))
            if refNumber > 1 {
                let supAttrs = OrderedMap()
                supAttrs.put("class", "footnote-ref")
                html.tag("sup", context.extendAttributes(def, "sup", supAttrs))
                html.raw(String(refNumber))
                html.tag("/sup")
            }
            // U+21A9 LEFTWARDS ARROW WITH HOOK
            html.raw("\u{21A9}")
            html.tag("/a")
            if i + 1 < refs.count {
                html.raw(" ")
            }
        }
    }

    private func referenceId(_ definitionKey: String, _ number: Int) -> String {
        "fnref" + definitionKey + (number == 1 ? "" : "-\(number)")
    }

    private func definitionKey(_ label: String?, _ number: Int) -> String {
        // Named definitions use the pattern "fn-{name}" and inline definitions use "fn{number}"
        // so as not to conflict. "fn{number}" is also what pandoc uses (for all types), starting
        // with number 1.
        if let label = label {
            return "-" + label
        } else {
            return "\(number)"
        }
    }

    private func definitionId(_ definitionKey: String) -> String {
        "fn" + definitionKey
    }

    private func renderChildren(_ parent: Node) {
        var node = parent.firstChild
        while let current = node {
            let next = current.next
            context.render(current)
            node = next
        }
    }

    private final class DefinitionVisitor: AbstractVisitor {

        let definitions = DefinitionMap<FootnoteDefinition>(FootnoteDefinition.self)

        override func visit(_ customBlock: CustomBlock) {
            if let def = customBlock as? FootnoteDefinition {
                definitions.putIfAbsent(def.label, def)
            } else {
                super.visit(customBlock)
            }
        }
    }

    /// Visit footnote references/inline footnotes inside the parent (but not the parent itself).
    /// We want a shallow visit because the caller wants to control when to descend.
    private final class ShallowReferenceVisitor: AbstractVisitor {
        private let parent: Node
        private let consumer: (Node) -> Void

        init(_ parent: Node, _ consumer: @escaping (Node) -> Void) {
            self.parent = parent
            self.consumer = consumer
        }

        override func visit(_ customNode: CustomNode) {
            if customNode is FootnoteReference {
                consumer(customNode)
            } else if customNode is InlineFootnote {
                if customNode === parent {
                    // Descend into the parent (inline footnotes can contain inline footnotes)
                    super.visit(customNode)
                } else {
                    // Don't descend here because we want to be shallow.
                    consumer(customNode)
                }
            } else {
                super.visit(customNode)
            }
        }
    }

    private final class ReferencedDefinition {
        /// The definition number, starting from 1, and in order in which they're referenced.
        let definitionNumber: Int

        /// The unique key of the definition. Together with a static prefix it forms the ID used
        /// in the HTML.
        let definitionKey: String

        /// The IDs of references for this definition, for backrefs.
        var references: [String] = []

        init(_ definitionNumber: Int, _ definitionKey: String) {
            self.definitionNumber = definitionNumber
            self.definitionKey = definitionKey
        }
    }

    private struct ReferenceInfo {
        /// The ID of the reference; in the corresponding definition, a link back to this
        /// reference will be rendered.
        let id: String

        /// The ID of the definition, for linking to the definition.
        let definitionId: String

        /// The definition number, rendered in superscript.
        let definitionNumber: Int

        init(_ id: String, _ definitionId: String, _ definitionNumber: Int) {
            self.id = id
            self.definitionId = definitionId
            self.definitionNumber = definitionNumber
        }
    }
}
