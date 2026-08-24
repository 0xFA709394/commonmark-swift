#if canImport(UIKit)
import UIKit

/// MarkdownView 的渲染样式。成员均为 UIKit 值类型,Objective-C 可直接读写。
/// 非线程安全:渲染期间请勿从其他线程修改;异步渲染通过 copy() 快照与主线程隔离。
@objc public final class MarkdownStyle: NSObject, NSCopying {

    /// 正文字体。
    @objc public var bodyFont: UIFont
    /// H1–H6 字体阶梯(6 个)。
    @objc public var headingFonts: [UIFont]
    /// 正文颜色。
    @objc public var textColor: UIColor
    /// 次要文本颜色(列表 marker、HTML、alt 文本等)。
    @objc public var secondaryTextColor: UIColor
    /// 链接颜色(经 linkTextAttributes 生效)。
    @objc public var linkColor: UIColor
    /// 链接触摸高亮色(HTML 路径触摸链接时短暂显示)。
    @objc public var linkHighlightColor: UIColor
    /// 行内代码/代码块字体(等宽)。
    @objc public var codeFont: UIFont
    /// 代码背景色。
    @objc public var codeBackgroundColor: UIColor
    /// 代码块圆角(预留;当前以背景色近似,不自定义 drawing)。
    @objc public var codeBlockCornerRadius: CGFloat
    /// 引用条颜色("▍" 前缀)。
    @objc public var quoteBarColor: UIColor
    /// 每级引用缩进宽度。
    @objc public var quoteIndent: CGFloat
    /// 段后间距。
    @objc public var paragraphSpacing: CGFloat
    /// 行距。
    @objc public var lineSpacing: CGFloat
    /// 表格边框色。
    @objc public var tableBorderColor: UIColor
    /// 表格网格线宽(默认 1 物理像素发丝线)。
    @objc public var tableBorderWidth: CGFloat
    /// 表格单元格水平内边距(垂直方向为其一半)。
    @objc public var tableCellPadding: CGFloat
    /// 表头底色。
    @objc public var tableHeaderBackgroundColor: UIColor
    /// 图片占位/加载中底色。
    @objc public var imagePlaceholderColor: UIColor
    /// 图片视图圆角。
    @objc public var imageCornerRadius: CGFloat
    /// 图片未加载时的占位高度。
    @objc public var imagePlaceholderHeight: CGFloat
    /// 图片高度上限。
    @objc public var maxImageHeight: CGFloat
    /// 自定义勾选图片;nil 时用 ☑/☐ 字符。
    @objc public var checkboxCheckedImage: UIImage?
    @objc public var checkboxUncheckedImage: UIImage?

    /// 默认样式(避免与 OC 的 default 关键字冲突,不命名为 default)。
    @objc public class var defaultStyle: MarkdownStyle {
        MarkdownStyle()
    }

    @objc public override init() {
        let body = UIFont.preferredFont(forTextStyle: .body)
        bodyFont = body
        headingFonts = [
            .preferredFont(forTextStyle: .largeTitle),
            .preferredFont(forTextStyle: .title1),
            .preferredFont(forTextStyle: .title2),
            .preferredFont(forTextStyle: .title3),
            .preferredFont(forTextStyle: .headline),
            .preferredFont(forTextStyle: .subheadline),
        ]
        textColor = .label
        secondaryTextColor = .secondaryLabel
        linkColor = .systemBlue
        linkHighlightColor = .systemRed
        codeFont = .monospacedSystemFont(ofSize: body.pointSize * 0.9, weight: .regular)
        codeBackgroundColor = .secondarySystemBackground
        codeBlockCornerRadius = 6
        quoteBarColor = .systemGray
        quoteIndent = 12
        paragraphSpacing = 8
        lineSpacing = 2
        tableBorderColor = .separator
        tableBorderWidth = 1 / UIScreen.main.scale
        tableCellPadding = 8
        tableHeaderBackgroundColor = .secondarySystemBackground
        imagePlaceholderColor = .secondarySystemBackground
        imageCornerRadius = 6
        imagePlaceholderHeight = 120
        maxImageHeight = 400
        checkboxCheckedImage = nil
        checkboxUncheckedImage = nil
        super.init()
    }

    /// 全部属性的值拷贝(渲染快照);异步渲染在后台线程只读快照,避免跨线程读写竞争。
    /// 注:NSObject 的 copy(with:) 对 Swift 不可见,须由本类显式声明 NSCopying 才能成为 witness。
    @objc public func copy(with zone: NSZone? = nil) -> Any {
        let clone = MarkdownStyle()
        clone.bodyFont = bodyFont
        clone.headingFonts = headingFonts
        clone.textColor = textColor
        clone.secondaryTextColor = secondaryTextColor
        clone.linkColor = linkColor
        clone.linkHighlightColor = linkHighlightColor
        clone.codeFont = codeFont
        clone.codeBackgroundColor = codeBackgroundColor
        clone.codeBlockCornerRadius = codeBlockCornerRadius
        clone.quoteBarColor = quoteBarColor
        clone.quoteIndent = quoteIndent
        clone.paragraphSpacing = paragraphSpacing
        clone.lineSpacing = lineSpacing
        clone.tableBorderColor = tableBorderColor
        clone.tableBorderWidth = tableBorderWidth
        clone.tableCellPadding = tableCellPadding
        clone.tableHeaderBackgroundColor = tableHeaderBackgroundColor
        clone.imagePlaceholderColor = imagePlaceholderColor
        clone.imageCornerRadius = imageCornerRadius
        clone.imagePlaceholderHeight = imagePlaceholderHeight
        clone.maxImageHeight = maxImageHeight
        clone.checkboxCheckedImage = checkboxCheckedImage
        clone.checkboxUncheckedImage = checkboxUncheckedImage
        return clone
    }
}
#endif
