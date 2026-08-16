#if !COCOAPODS
import CommonMark
#endif

/// Alert block for highlighting important information using `[!TYPE]` syntax.
///
/// 移植自 org.commonmark.ext.gfm.alerts.Alert
public final class Alert: CustomBlock {

    public let type: String

    public init(_ type: String) {
        self.type = type
    }

    /// Whether this alert has any body content (not including the title).
    ///
    /// - Examples where this would be `true`:
    ///   `> [!NOTE]\n> Body text` and `> [!NOTE] Custom title\n> Body text`
    /// - Examples where this would be `false`:
    ///   `> [!NOTE]` and `> [!NOTE]\n>\n>` and `> [!NOTE] Custom title`
    public var hasBody: Bool {
        if let first = firstChild {
            if first is AlertTitle {
                // Body exists if there's a sibling after AlertTitle
                return first.next != nil
            } else {
                // Body exists if there are any children
                return true
            }
        }
        return false
    }
}
