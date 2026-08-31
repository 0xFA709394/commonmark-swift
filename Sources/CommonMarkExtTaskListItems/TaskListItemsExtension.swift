#if !COCOAPODS
import CommonMark
#endif

/// Extension for adding task list items.
///
/// Create it with `TaskListItemsExtension()` and then configure it on the parser and renderer.
///
/// 移植自 org.commonmark.ext.task.list.items.TaskListItemsExtension
public final class TaskListItemsExtension: ParserExtension, HtmlRendererExtension,
    MarkdownRendererExtension
{

    public init() {}

    @available(*, deprecated, message: "use TaskListItemsExtension()")
    public static func create() -> any Extension {
        TaskListItemsExtension()
    }

    public func extend(parserBuilder: Parser.Builder) {
        parserBuilder._appendPostProcessor(TaskListItemPostProcessor())
    }

    public func extend(rendererBuilder: HtmlRenderer.Builder) {
        rendererBuilder._appendNodeRendererFactory(HtmlFactoryImpl())
    }

    public func extend(rendererBuilder: MarkdownRenderer.Builder) {
        rendererBuilder._appendNodeRendererFactory(MarkdownFactoryImpl())
    }
}

private struct HtmlFactoryImpl: HtmlNodeRendererFactory {
    func create(_ context: any HtmlNodeRendererContext) -> NodeRenderer {
        TaskListItemHtmlNodeRenderer(context)
    }
}

private struct MarkdownFactoryImpl: MarkdownNodeRendererFactory {
    func create(_ context: any MarkdownNodeRendererContext) -> NodeRenderer {
        TaskListItemMarkdownNodeRenderer(context)
    }

    var specialCharacters: Set<Character> { [] }
}
