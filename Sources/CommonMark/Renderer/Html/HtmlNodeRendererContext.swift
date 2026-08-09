/// 移植自 org.commonmark.renderer.html.HtmlNodeRendererContext
public protocol HtmlNodeRendererContext {
    /// - Parameter url: to be encoded
    /// - Returns: an encoded URL (depending on the configuration)
    func encodeUrl(_ url: String) -> String

    /// Let extensions modify the HTML tag attributes.
    ///
    /// - Parameters:
    ///   - node: the node for which the attributes are applied
    ///   - tagName: the HTML tag name that these attributes are for (e.g. `h1`, `pre`, `code`)
    ///   - attributes: the attributes that were calculated by the renderer
    /// - Returns: the extended attributes with added/updated/removed entries
    func extendAttributes(_ node: Node, _ tagName: String, _ attributes: OrderedMap) -> OrderedMap

    /// the HTML writer to use
    var writer: HtmlWriter { get }

    /// HTML that should be rendered for a soft line break
    var softbreak: String { get }

    /// Render the specified node and its children using the configured renderers. This should be
    /// used to render child nodes; be careful not to pass the node that is being rendered, that
    /// would result in an endless loop.
    func render(_ node: Node)

    /// whether HTML blocks and tags should be escaped or not
    var shouldEscapeHtml: Bool { get }

    /// whether documents that only contain a single paragraph should be rendered without the
    /// `<p>` tag
    var shouldOmitSingleParagraphP: Bool { get }

    /// true if the `UrlSanitizer` should be used.
    var shouldSanitizeUrls: Bool { get }

    /// Sanitizer to use for securing `Link` href and `Image` src if `shouldSanitizeUrls` is true.
    var urlSanitizer: UrlSanitizer { get }
}
