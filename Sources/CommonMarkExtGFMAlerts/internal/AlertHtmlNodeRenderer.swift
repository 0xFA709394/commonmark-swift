#if !COCOAPODS
import CommonMark
#endif

/// 移植自 org.commonmark.ext.gfm.alerts.internal.AlertHtmlNodeRenderer
final class AlertHtmlNodeRenderer: AlertNodeRenderer {

    private let htmlWriter: HtmlWriter
    private let context: any HtmlNodeRendererContext
    private let allowedTypes: [String: String]

    init(_ context: any HtmlNodeRendererContext, _ allowedTypes: [String: String]) {
        self.htmlWriter = context.writer
        self.context = context
        self.allowedTypes = allowedTypes
    }

    override func renderAlert(_ alert: Alert) {
        let type = alert.type
        // 手工构造的 Alert 可能带有未注册的 type;此时回退为 type 原名作为默认标题,
        // 不崩溃(preconditionFailure 不可捕获)。
        let defaultTitle = allowedTypes[type] ?? type
        let cssClass = type.lowercased()

        htmlWriter.line()
        let attributes = OrderedMap()
        attributes.put("class", "markdown-alert markdown-alert-" + cssClass)
        attributes.put("data-alert-type", cssClass)

        htmlWriter.tag("div", context.extendAttributes(alert, "div", attributes))
        htmlWriter.line()

        // Render alert title
        let titleAttrs = OrderedMap()
        titleAttrs.put("class", "markdown-alert-title")
        htmlWriter.tag("p", context.extendAttributes(alert, "p", titleAttrs))
        if let first = alert.firstChild as? AlertTitle {
            renderChildren(first)
        } else {
            htmlWriter.text(defaultTitle)
        }
        htmlWriter.tag("/p")
        htmlWriter.line()

        // Render children (the alert content)
        renderChildren(alert)

        htmlWriter.tag("/div")
        htmlWriter.line()
    }

    override func renderNode(_ node: Node) {
        context.render(node)
    }
}
