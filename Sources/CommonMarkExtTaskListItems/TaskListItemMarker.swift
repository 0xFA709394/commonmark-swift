#if !COCOAPODS
import CommonMark
#endif

/// A marker node indicating that a list item contains a task.
///
/// 移植自 org.commonmark.ext.task.list.items.TaskListItemMarker
public final class TaskListItemMarker: CustomNode {

    public let checked: Bool

    public init(_ checked: Bool) {
        self.checked = checked
    }
}
