#if canImport(UIKit)
import UIKit

/// 嵌入视图管理器(内部):附件 ↔ 视图映射、几何定位、尺寸回填。
final class EmbeddedViewManager {

    struct Entry {
        let content: EmbeddedContent
        let view: UIView
        var characterRange: NSRange
    }

    private(set) var entries: [Entry] = []
    private weak var textView: UITextView?

    /// 全量重建:移除旧视图 → 工厂创建 → 定位附件字符 → 同步尺寸 → 首次定位。
    func install(
        contents: [EmbeddedContent], in textView: UITextView,
        makeView: (EmbeddedContent) -> UIView
    ) {
        removeAll()
        self.textView = textView

        var rangeByID: [UUID: NSRange] = [:]
        textView.textStorage.enumerateAttribute(
            .attachment, in: NSRange(location: 0, length: textView.textStorage.length)
        ) { value, range, _ in
            if let attachment = value as? EmbeddedTextAttachment {
                rangeByID[attachment.contentID] = range
            }
        }

        for content in contents {
            guard let range = rangeByID[content.id] else { continue }
            let view = makeView(content)
            if let sizing = view as? EmbeddedViewSizing {
                sizing.onSizeChange = { [weak self, weak textView] in
                    guard let self, let textView else { return }
                    self.syncAttachmentSizes(in: textView)
                    self.layoutViews()
                }
            }
            textView.addSubview(view)
            entries.append(Entry(content: content, view: view, characterRange: range))
        }
        syncAttachmentSizes(in: textView)
        layoutViews()
    }

    /// 按附件字符矩形定位所有嵌入视图(由 MarkdownView.layoutSubviews 驱动)。
    func layoutViews() {
        guard let textView else { return }
        for entry in entries {
            let glyphRange = textView.layoutManager.glyphRange(
                forCharacterRange: entry.characterRange, actualCharacterRange: nil)
            var rect = textView.layoutManager.boundingRect(
                forGlyphRange: glyphRange, in: textView.textContainer)
            rect.origin.x += textView.textContainerInset.left
            rect.origin.y += textView.textContainerInset.top
            entry.view.frame = rect
        }
    }

    func removeAll() {
        for entry in entries { entry.view.removeFromSuperview() }
        entries = []
        textView = nil
    }

    /// 视图期望高度 → 附件 bounds(宽度保持渲染期设定);变化时局部重排。
    private func syncAttachmentSizes(in textView: UITextView) {
        for entry in entries {
            guard let attachment = entry.content.attachment else { continue }
            let width = attachment.bounds.width
            let height: CGFloat
            if let sizing = entry.view as? EmbeddedViewSizing {
                height = sizing.preferredHeight(forWidth: width)
            } else {
                height = entry.view.sizeThatFits(
                    CGSize(width: width, height: CGFloat.greatestFiniteMagnitude)
                ).height
            }
            guard height > 0, height != attachment.bounds.height else { continue }
            attachment.bounds = CGRect(x: 0, y: 0, width: width, height: height)
            textView.textStorage.edited(
                .editedAttributes, range: entry.characterRange, changeInLength: 0)
            textView.layoutManager.invalidateGlyphs(
                forCharacterRange: entry.characterRange, changeInLength: 0, actualCharacterRange: nil)
            textView.layoutManager.invalidateLayout(
                forCharacterRange: entry.characterRange, actualCharacterRange: nil)
        }
    }

    /// 文本可用宽度(扣除 inset 与行碎片 padding)。
    static func contentWidth(of textView: UITextView) -> CGFloat {
        textView.bounds.width
            - textView.textContainerInset.left - textView.textContainerInset.right
            - textView.textContainer.lineFragmentPadding * 2
    }
}
#endif
