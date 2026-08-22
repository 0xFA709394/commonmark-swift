#if canImport(UIKit)
import UIKit

/// 按运行时尺寸绘制附件占位图:圆角浅灰底 + 居中 SF Symbol + 可选右下角标注。
/// UITextView 路径下 video/iframe/object 附件无原生绘制,用此占位使其可见。
enum AttachmentPlaceholder {

    static let defaultSize = CGSize(width: 64, height: 64)

    static func image(
        size: CGSize, icon: String, tint: UIColor, label: String?
    ) -> UIImage? {
        let drawSize: CGSize
        if size.width > 0, size.height > 0 {
            drawSize = size
        } else {
            drawSize = defaultSize
        }

        let format = UIGraphicsImageRendererFormat()
        format.scale = UIScreen.main.scale
        let renderer = UIGraphicsImageRenderer(size: drawSize, format: format)
        return renderer.image { _ in
            let rect = CGRect(origin: .zero, size: drawSize)
            // 圆角浅灰底
            UIColor.systemGray6.setFill()
            UIBezierPath(roundedRect: rect, cornerRadius: 6).fill()

            // 细边框
            tint.withAlphaComponent(0.3).setStroke()
            let border = UIBezierPath(roundedRect: rect.insetBy(dx: 0.5, dy: 0.5), cornerRadius: 6)
            border.lineWidth = 1
            border.stroke()

            // 居中 SF Symbol 图标(约 40% 短边),失败则回退纯文字
            let iconLength = min(drawSize.width, drawSize.height) * 0.4
            if let symbol = UIImage(systemName: icon)?
                .applyingSymbolConfiguration(.init(pointSize: iconLength, weight: .regular))?
                .withTintColor(tint, renderingMode: .alwaysOriginal)
            {
                let iconRect = CGRect(
                    x: drawSize.width / 2 - symbol.size.width / 2,
                    y: drawSize.height / 2 - symbol.size.height / 2,
                    width: symbol.size.width,
                    height: symbol.size.height)
                symbol.draw(in: iconRect)
            } else if let fallback = fallbackGlyph(for: icon) {
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: iconLength, weight: .regular),
                    .foregroundColor: tint,
                ]
                let str = NSAttributedString(string: fallback, attributes: attrs)
                let textRect = CGRect(
                    x: 0, y: (drawSize.height - str.size().height) / 2,
                    width: drawSize.width, height: str.size().height)
                str.draw(in: textRect)
            }

            // 可选右下角标注
            if let label, !label.isEmpty {
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: 10),
                    .foregroundColor: tint.withAlphaComponent(0.8),
                ]
                let str = NSAttributedString(string: label, attributes: attrs)
                let textSize = str.size()
                let labelRect = CGRect(
                    x: drawSize.width - textSize.width - 4,
                    y: drawSize.height - textSize.height - 2,
                    width: textSize.width, height: textSize.height)
                str.draw(at: labelRect.origin)
            }
        }
    }

    /// SF Symbol 不可用时的纯文字回退。
    private static func fallbackGlyph(for icon: String) -> String? {
        switch icon {
        case "play.fill": return "▶"
        case "link": return "⛓"
        case "square.dashed": return "▢"
        case "photo": return "🖼"
        default: return nil
        }
    }
}
#endif
