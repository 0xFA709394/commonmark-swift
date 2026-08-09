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
        if let def = context.getDefinition(LinkReferenceDefinition.self, ref) {
            // Reference link
            return CoreLinkProcessor.process(linkInfo, scanner, def.destination ?? "", def.title)
        }
        return LinkResult.none()
    }

    private static func process(
        _ linkInfo: LinkInfo, _ scanner: Scanner, _ destination: String, _ title: String?
    ) -> LinkResult {
        if let marker = linkInfo.marker, marker.literal == "!" {
            return LinkResult.wrapTextIn(Image(destination, title), scanner.position())
                .includeMarker()
        }
        return LinkResult.wrapTextIn(Link(destination, title), scanner.position())
    }
}
