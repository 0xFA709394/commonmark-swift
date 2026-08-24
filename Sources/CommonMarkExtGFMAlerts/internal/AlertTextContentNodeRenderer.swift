#if !COCOAPODS
import CommonMark
#endif

/// 移植自 org.commonmark.ext.gfm.alerts.internal.AlertTextContentNodeRenderer
final class AlertTextContentNodeRenderer: AlertNodeRenderer {

    private let context: any TextContentNodeRendererContext
    private let textContent: TextContentWriter
    private let allowedTypes: [String: String]

    init(_ context: any TextContentNodeRendererContext, _ allowedTypes: [String: String]) {
        self.context = context
        self.textContent = context.writer
        self.allowedTypes = allowedTypes
    }

    override func renderAlert(_ alert: Alert) {
        let type = alert.type
        // 手工构造的 Alert 可能带有未注册的 type;此时回退为 type 原名作为默认标题,
        // 不崩溃(preconditionFailure 不可捕获)。
        let defaultTitle = allowedTypes[type] ?? type

        if let first = alert.firstChild as? AlertTitle {
            renderChildren(first)
        } else {
            textContent.write(defaultTitle)
        }

        if alert.hasBody {
            if context.lineBreakRendering == .strip {
                textContent.write(": ")
            } else {
                textContent.block()
            }
            renderChildren(alert)
        }

        textContent.block()
    }

    override func renderNode(_ node: Node) {
        context.render(node)
    }
}
