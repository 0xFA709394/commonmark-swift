#if canImport(UIKit)
import UIKit

/// 把带 contentURL 的附件 run 注入 .link(若该 run 无 .link),复用现有 onLinkTap/linkDelegate。
/// UITextView 路径下附件不跑 CMKTextAttachmentDrawing 委托,靠 .link attribute 接通点击。
enum HTMLAttachmentLinkInjector {

    static func inject(into string: NSMutableAttributedString) {
        let full = NSRange(location: 0, length: string.length)
        string.enumerateAttribute(.attachment, in: full, options: []) { value, range, _ in
            guard let attachment = value as? TextAttachment,
                let url = attachment.contentURL ?? attachment.hyperLinkURL
            else { return }
            // 仅在该 run 尚无 .link 时注入,避免覆盖 <a> 已有链接
            let existing = string.attribute(.link, at: range.location, effectiveRange: nil)
            if existing == nil {
                string.addAttribute(.link, value: url, range: range)
            }
        }
    }
}
#endif
