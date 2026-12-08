#if !COCOAPODS
import CommonMark
#endif

/// 移植自 org.commonmark.ext.autolink.internal.AutolinkPostProcessor
final class AutolinkPostProcessor: PostProcessor {

    private let linkExtractor: LinkExtractor

    init(_ linkTypes: Set<AutolinkType>) {
        precondition(!linkTypes.isEmpty, "linkTypes must not be empty")

        var types = Set<LinkType>()
        for linkType in linkTypes {
            switch linkType {
            case .url:
                types.insert(.url)
            case .email:
                types.insert(.email)
            case .www:
                types.insert(.www)
            }
        }

        self.linkExtractor = LinkExtractor.builder().linkTypes(types).build()
    }

    func process(_ node: Node) -> Node {
        node.accept(AutolinkVisitor(self))
        return node
    }

    private func linkify(_ originalTextNode: Text) {
        let literal = originalTextNode.literal ?? ""

        var lastNode: Node = originalTextNode
        let sourceSpans = originalTextNode.sourceSpans
        let sourceSpan = sourceSpans.count == 1 ? sourceSpans[0] : nil

        let spans = linkExtractor.extractSpans(literal)
        for (spanIndex, span) in spans.enumerated() {
            let isLast = spanIndex == spans.count - 1
            if lastNode === originalTextNode && isLast && !(span is LinkSpan) {
                // Didn't find any links, don't bother changing existing node.
                return
            }

            let textNode = AutolinkPostProcessor.createTextNode(literal, span, sourceSpan)
            if let linkSpan = span as? LinkSpan {
                let destination = AutolinkPostProcessor.getDestination(linkSpan, textNode.literal ?? "")

                let linkNode = Link(destination, nil)
                linkNode.appendChild(textNode)
                linkNode.sourceSpans = textNode.sourceSpans
                lastNode = AutolinkPostProcessor.insertNode(linkNode, lastNode)
            } else {
                lastNode = AutolinkPostProcessor.insertNode(textNode, lastNode)
            }
        }

        // Original node no longer needed
        originalTextNode.unlink()
    }

    private static func createTextNode(_ literal: String, _ span: any Span, _ sourceSpan: SourceSpan?) -> Text {
        let beginIndex = span.beginIndex
        let endIndex = span.endIndex
        let text = literal.utf16Substring(from: beginIndex, to: endIndex)
        let textNode = Text(text)
        if let sourceSpan = sourceSpan {
            textNode.appendSourceSpan(sourceSpan.subspan(from: beginIndex, to: endIndex))
        }
        return textNode
    }

    private static func getDestination(_ linkSpan: LinkSpan, _ linkText: String) -> String {
        switch linkSpan.type {
        case .email:
            return "mailto:" + linkText
        case .www:
            // Use http instead of https (see https://github.github.com/gfm/#extended-www-autolink)
            return "http://" + linkText
        default:
            return linkText
        }
    }

    private static func insertNode(_ node: Node, _ insertAfterNode: Node) -> Node {
        insertAfterNode.insertAfter(node)
        return node
    }

    private final class AutolinkVisitor: AbstractVisitor {
        var inLink = 0
        let owner: AutolinkPostProcessor

        init(_ owner: AutolinkPostProcessor) {
            self.owner = owner
        }

        override func visit(_ link: Link) {
            inLink += 1
            super.visit(link)
            inLink -= 1
        }

        override func visit(_ text: Text) {
            if inLink == 0 {
                owner.linkify(text)
            }
        }
    }
}
