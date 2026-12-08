/// 移植自 org.commonmark.internal.inline.CoreLinkProcessor
final class CoreLinkProcessor: LinkProcessor {

    func process(_ linkInfo: LinkInfo, _ scanner: Scanner, _ context: InlineParserContext) -> LinkResult? {
        if let destination = linkInfo.destination {
            // Inline link
            return CoreLinkProcessor.process(linkInfo, scanner, destination, linkInfo.title)
        }

        let ref: String
        if let label = linkInfo.label, !label.isEmpty {
            ref = label
        } else {
            ref = linkInfo.text
        }
        if let def = context.definition(of: LinkReferenceDefinition.self, for: ref) {
            // Reference link
            return CoreLinkProcessor.process(linkInfo, scanner, def.destination ?? "", def.title)
        }
        return nil
    }

    private static func process(
        _ linkInfo: LinkInfo, _ scanner: Scanner, _ destination: String, _ title: String?
    ) -> LinkResult {
        if let marker = linkInfo.marker, marker.literal == "!" {
            return LinkResult.wrapText(in: Image(destination, title), at: scanner.currentPosition)
                .includingMarker()
        }
        return LinkResult.wrapText(in: Link(destination, title), at: scanner.currentPosition)
    }
}
