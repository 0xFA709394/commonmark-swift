#if !COCOAPODS
import CommonMark
#endif
import Foundation

/// 移植自 org.commonmark.ext.task.list.items.internal.TaskListItemPostProcessor
final class TaskListItemPostProcessor: PostProcessor {

    /// Java: "^\\[([xX\\s])]\\s+(.*)" — Java `\s` 为 ASCII 空白,展开保语义
    private static let regexTaskListItem = try! NSRegularExpression(
        pattern: "^\\[([xX \t\n\u{B}\u{C}\r])][ \t\n\u{B}\u{C}\r]+(.*)")

    func process(_ node: Node) -> Node {
        node.accept(TaskListItemVisitor())
        return node
    }

    private final class TaskListItemVisitor: AbstractVisitor {
        override func visit(_ listItem: ListItem) {
            if let child = listItem.firstChild as? Paragraph,
                let textNode = child.firstChild as? Text
            {
                let literal = textNode.literal ?? ""
                let fullRange = NSRange(location: 0, length: literal.utf16Count)
                // Java matcher.matches() = 全串匹配
                if let matcher = TaskListItemPostProcessor.regexTaskListItem.firstMatch(
                    in: literal, range: fullRange),
                    matcher.range == fullRange
                {
                    let group1 = literal.utf16Substring(
                        from: matcher.range(at: 1).location, to: NSMaxRange(matcher.range(at: 1)))
                    let isChecked = group1 == "X" || group1 == "x"

                    // Add the task list item marker node as the first child of the list item.
                    listItem.prependChild(TaskListItemMarker(isChecked))

                    // Parse the node using the input after the task marker (group 2). (Note that
                    // the String has been trimmed, so we should add a space between the
                    // TaskListItemMarker and the text that follows it when we render it).
                    textNode.literal = literal.utf16Substring(
                        from: matcher.range(at: 2).location, to: NSMaxRange(matcher.range(at: 2)))
                }
            }
            visitChildren(listItem)
        }
    }
}
