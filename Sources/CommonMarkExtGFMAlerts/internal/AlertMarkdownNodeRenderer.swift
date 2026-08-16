#if !COCOAPODS
import CommonMark
#endif

/// 移植自 org.commonmark.ext.gfm.alerts.internal.AlertMarkdownNodeRenderer
final class AlertMarkdownNodeRenderer: AlertNodeRenderer {

    private let writer: MarkdownWriter
    private let context: any MarkdownNodeRendererContext

    init(_ context: any MarkdownNodeRendererContext) {
        self.writer = context.writer
        self.context = context
    }

    override func renderAlert(_ alert: Alert) {
        // First line: > [!TYPE]
        writer.writePrefix("> ")
        writer.pushPrefix("> ")
        writer.raw("[!" + alert.type + "]")

        // Custom title if present, also on the first line.
        if let first = alert.firstChild as? AlertTitle {
            writer.raw(" ")
            renderChildren(first)
        }

        if alert.hasBody {
            writer.line()
            renderChildren(alert)
        }

        writer.popPrefix()
        writer.block()
    }

    override func renderNode(_ node: Node) {
        context.render(node)
    }
}
