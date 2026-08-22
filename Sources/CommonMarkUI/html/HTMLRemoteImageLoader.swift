#if canImport(UIKit)
import UIKit

/// HTML 远程图片异步加载协调器(内部)。
/// 枚举 textStorage 中的远程 ImageTextAttachment,经 MarkdownImageLoader 加载后就地更新并局部重排。
enum HTMLRemoteImageLoader {

    static func loadRemoteImages(in textView: UITextView, loader: any MarkdownImageLoader) {
        let storage = textView.textStorage
        var targets: [(attachment: ImageTextAttachment, url: URL, range: NSRange)] = []
        storage.enumerateAttribute(
            .attachment, in: NSRange(location: 0, length: storage.length)
        ) { value, range, _ in
            if let att = value as? ImageTextAttachment,
                let url = att.contentURL, !url.isFileURL
            {
                targets.append((att, url, range))
            }
        }

        for (attachment, url, range) in targets {
            loader.loadImage(for: url) { [weak textView, weak attachment] image in
                guard let textView, let attachment else { return }
                guard let image else { return }  // 失败保留占位图
                attachment.image = image  // 触发 _updateSizes 更新 displaySize
                // 校验 range 仍有效(re-render 可能已改变文本)
                guard range.upperBound <= textView.textStorage.length else { return }
                textView.textStorage.edited(.editedAttributes, range: range, changeInLength: 0)
                textView.layoutManager.invalidateGlyphs(
                    forCharacterRange: range, changeInLength: 0, actualCharacterRange: nil)
                textView.layoutManager.invalidateLayout(
                    forCharacterRange: range, actualCharacterRange: nil)
            }
        }
    }
}
#endif
