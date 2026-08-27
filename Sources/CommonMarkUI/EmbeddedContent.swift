#if canImport(UIKit)
import UIKit

/// 表格内容模型(Swift/OC 均可用)。
@objc public final class MarkdownTableModel: NSObject {

    /// 表头单元格(富文本,保留行内样式与链接)。
    @objc public let header: [NSAttributedString]
    /// 每列对齐方式(NSTextAlignment.rawValue 的 NSNumber 包装;枚举数组在 @objc 中不可表示)。
    /// NSTextAlignment.natural 表示 markdown 未指定。
    @objc public let alignments: [NSNumber]
    /// 数据行(每行单元格数可能少于表头)。
    @objc public let rows: [[NSAttributedString]]

    @objc public init(header: [NSAttributedString], alignments: [NSNumber], rows: [[NSAttributedString]]) {
        self.header = header
        self.alignments = alignments
        self.rows = rows
        super.init()
    }

    /// Swift 便捷构造:直接传 NSTextAlignment 数组。
    public convenience init(
        header: [NSAttributedString], alignmentValues: [NSTextAlignment], rows: [[NSAttributedString]]
    ) {
        self.init(
            header: header,
            alignments: alignmentValues.map { NSNumber(value: $0.rawValue) },
            rows: rows)
    }

    /// Swift 便捷访问:alignments 的 NSTextAlignment 形态。
    public var alignmentValues: [NSTextAlignment] {
        alignments.compactMap { NSTextAlignment(rawValue: $0.intValue) }
    }
}

/// 图片内容模型(Swift/OC 均可用)。
@objc public final class MarkdownImageModel: NSObject {

    /// 图片 URL;destination 非法(含空白/无法解析)时为 nil。
    @objc public let url: URL?
    /// alt 文本。
    @objc public let altText: String
    /// ImageAttributes 扩展 `{width=}` 指定值(仅纯数字生效)。
    /// NSNumber 包装(CGFloat? 在 @objc 中不可表示)。
    @objc public let width: NSNumber?
    /// ImageAttributes 扩展 `{height=}` 指定值(仅纯数字生效)。
    @objc public let height: NSNumber?

    @objc public init(url: URL?, altText: String, width: NSNumber?, height: NSNumber?) {
        self.url = url
        self.altText = altText
        self.width = width
        self.height = height
        super.init()
    }
}

/// 渲染期产生的嵌入内容(内部)。
struct EmbeddedContent {
    enum Kind {
        case table(MarkdownTableModel)
        case image(MarkdownImageModel)
    }
    let id = UUID()
    let kind: Kind
    /// 弱引用:附件由 attributedText 持有。
    weak var attachment: EmbeddedTextAttachment?

    init(kind: Kind) {
        self.kind = kind
    }
}

/// 渲染器输出(内部):富文本 + 嵌入内容(按文档顺序)。
struct MarkdownRenderResult {
    let string: NSAttributedString
    let embeddedContents: [EmbeddedContent]
}

/// 嵌入视图占位附件:不携带图像,仅携带 contentID 供管理器定位。
/// bounds 即 TextKit 为其保留的排版区域。
final class EmbeddedTextAttachment: NSTextAttachment {
    /// NSTextAttachment 的 ObjC 初始化链路(init(coder:) 内部会经 self 动态分发到
    /// init(data:ofType:))会触发 Swift 存储属性的重复默认初始化;因此 init(coder:)
    /// 必须在 super.init 之后再解码赋值。
    /// 默认值保证任何路径下 contentID 稳定(此前 `_contentID ?? UUID()` 每次访问都生成新值)。
    private var _contentID = UUID()

    var contentID: UUID { _contentID }

    init(contentID: UUID) {
        _contentID = contentID
        super.init(data: nil, ofType: nil)
    }

    /// NSTextAttachment 的指定初始化器;子类必须显式重写,否则 ObjC 侧调用会命中
    /// 编译器生成的陷阱。
    override init(data contentData: Data?, ofType uti: String?) {
        super.init(data: contentData, ofType: uti)
    }

    /// 支持拷贝/粘贴板归档(UITextView 可复制选中附件)。
    required init?(coder: NSCoder) {
        super.init(coder: coder)
        if let string = coder.decodeObject(forKey: "contentID") as? String,
            let id = UUID(uuidString: string)
        {
            _contentID = id
        } else {
            _contentID = UUID()
        }
    }

    override func encode(with coder: NSCoder) {
        super.encode(with: coder)
        coder.encode(contentID.uuidString, forKey: "contentID")
    }
}

/// 嵌入视图尺寸同步协议;内置与自定义视图均可遵守。
/// 不遵守时管理器回退到 `sizeThatFits(_:)`。
public protocol EmbeddedViewSizing: AnyObject {
    /// 返回给定宽度下的期望高度。
    func preferredHeight(forWidth width: CGFloat) -> CGFloat
    /// 高度变化回调(如图片异步加载完成)。
    var onSizeChange: (() -> Void)? { get set }
}
#endif
