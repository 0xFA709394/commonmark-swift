#if canImport(UIKit)
import UIKit
#if !COCOAPODS
import CommonMark
import CommonMarkExtAutolink
import CommonMarkExtFootnotes
import CommonMarkExtGFMAlerts
import CommonMarkExtGFMStrikethrough
import CommonMarkExtGFMTables
import CommonMarkExtHeadingAnchor
import CommonMarkExtImageAttributes
import CommonMarkExtIns
import CommonMarkExtTaskListItems
import CommonMarkExtYAMLFrontMatter
#endif

/// 链接点击回调(Objective-C 用;Swift 侧优先用 onLinkTap)。
@objc public protocol MarkdownViewLinkDelegate: AnyObject {
    /// 返回 true 表示已处理(不再走默认打开行为);返回 false 走默认行为。
    @objc optional func markdownView(_ markdownView: MarkdownView, shouldOpenURL url: URL) -> Bool
}

/// 嵌入视图工厂与图片点击的 Objective-C 代理(Swift 侧优先用 *Provider/onImageTap 闭包)。
@objc public protocol MarkdownViewEmbeddedDelegate: AnyObject {
    /// 返回自定义表格视图;返回 nil 使用内置 MarkdownTableView。
    @objc optional func markdownView(_ markdownView: MarkdownView, viewForTable model: MarkdownTableModel) -> UIView?
    /// 返回自定义图片视图;返回 nil 使用内置 MarkdownImageView。
    @objc optional func markdownView(_ markdownView: MarkdownView, viewForImage model: MarkdownImageModel) -> UIView?
    /// 图片点击。
    @objc optional func markdownView(_ markdownView: MarkdownView, didTapImageWithURL url: URL?, altText: String)
}

/// Markdown 原生渲染组件:传入 markdown 字符串即解析并用 TextKit 渲染显示。
/// Swift 与 Objective-C 均可调用。
@objc public final class MarkdownView: UITextView {

    private static let extensions: [any Extension] = [
        StrikethroughExtension.create(),
        InsExtension.create(),
        HeadingAnchorExtension.create(),
        TaskListItemsExtension.create(),
        ImageAttributesExtension.create(),
        AutolinkExtension.create(),
        YamlFrontMatterExtension.create(),
        TablesExtension.create(),
        AlertsExtension.create(),
        FootnotesExtension.create(),
    ]
    private static let parser = Parser.builder().extensions(extensions).build()

    /// markdown 原文;设置时同步解析并渲染。
    @objc public var markdown: String = "" {
        didSet {
            activeContent = .markdown
            renderActiveContent()
        }
    }

    /// HTML 原文;设置时经内化的 HTML builder 同步渲染。与 markdown 相互独立,后写生效。
    @objc public var html: String = "" {
        didSet {
            activeContent = .html
            renderActiveContent()
        }
    }

    /// 当前生效的内容源(markdown/html 后写覆盖前者的显示)。
    private enum ActiveContent {
        case markdown
        case html
    }
    private var activeContent: ActiveContent = .markdown

    /// 渲染样式;设置时对当前生效内容重新渲染。
    @objc public var style: MarkdownStyle = .defaultStyle {
        didSet {
            applyStyle()
            renderActiveContent()
        }
    }

    /// 链接点击拦截;返回 false 走默认行为(仅 Swift,OC 用 linkDelegate)。
    public var onLinkTap: ((URL) -> Bool)?

    /// OC 等价回调。
    @objc public weak var linkDelegate: (any MarkdownViewLinkDelegate)?

    /// 图片加载器;默认 URLSessionImageLoader.shared。
    @objc public var imageLoader: any MarkdownImageLoader = URLSessionImageLoader.shared

    /// 嵌入视图工厂/图片点击的 OC 代理(Swift 闭包优先)。
    @objc public weak var embeddedDelegate: (any MarkdownViewEmbeddedDelegate)?

    /// 自定义表格视图工厂;返回 nil 使用内置视图(仅 Swift,OC 用 embeddedDelegate)。
    public var tableViewProvider: ((MarkdownTableModel) -> UIView?)?

    /// 自定义图片视图工厂;返回 nil 使用内置视图(仅 Swift,OC 用 embeddedDelegate)。
    public var imageViewProvider: ((MarkdownImageModel) -> UIView?)?

    /// 图片点击回调(仅 Swift;OC 用 embeddedDelegate)。
    public var onImageTap: ((URL?, String) -> Void)?

    /// 当前渲染结果中的嵌入内容(内部;测试可访问)。
    private(set) var embeddedContents: [EmbeddedContent] = []

    /// 渲染结果中的表格模型(按文档顺序;只读,供检查与测试)。
    @objc public var renderedTableModels: [MarkdownTableModel] {
        embeddedContents.compactMap {
            if case .table(let model) = $0.kind { return model }
            return nil
        }
    }

    private let embeddedViewManager = EmbeddedViewManager()
    private var lastRenderedWidth: CGFloat = 0

    /// 异步渲染开关:为 true 时,html/markdown 解析与 attributed string 构建在后台线程,
    /// 结果回主线程应用,不阻塞主线程。默认 false(同步,设置后 attributedText 立即可用)。
    @objc public var rendersAsynchronously: Bool = false

    /// 代际守卫:异步渲染完成时若已有更新渲染则丢弃。
    private var renderGeneration = 0
    /// 在途异步渲染的目标宽度(同宽不重复排队);无在途渲染时为 0。
    private var inFlightRenderWidth: CGFloat = 0
    /// 在途异步渲染任务;每次发起新渲染时取消旧任务,避免大文档重复解析。
    private var renderTask: Task<Void, Never>?

    public override init(frame: CGRect, textContainer: NSTextContainer?) {
        super.init(frame: frame, textContainer: textContainer)
        commonInit()
    }

    public required init?(coder: NSCoder) {
        super.init(coder: coder)
        commonInit()
    }

    private func commonInit() {
        isEditable = false
        isScrollEnabled = true
        delegate = self
        applyStyle()

        let highlightGesture = UILongPressGestureRecognizer(
            target: self, action: #selector(handleLinkHighlightGesture(_:)))
        highlightGesture.minimumPressDuration = 0.01
        highlightGesture.cancelsTouchesInView = false
        addGestureRecognizer(highlightGesture)
    }

    private func applyStyle() {
        textContainerInset = UIEdgeInsets(top: 8, left: 8, bottom: 8, right: 8)
        linkTextAttributes = [.foregroundColor: style.linkColor]
    }

    // MARK: - 链接触摸高亮

    /// 当前高亮链接 range 与原色(重渲染时必须清除,避免过期 range 写入新文本)。
    private(set) var highlightedLinkRange: NSRange?
    private(set) var highlightedLinkOriginalColor: UIColor?

    @objc private func handleLinkHighlightGesture(_ gesture: UILongPressGestureRecognizer) {
        switch gesture.state {
        case .began:
            let point = gesture.location(in: self)
            let layoutPoint = CGPoint(
                x: point.x - textContainerInset.left, y: point.y - textContainerInset.top)
            let index = layoutManager.characterIndex(
                for: layoutPoint, in: textContainer, fractionOfDistanceBetweenInsertionPoints: nil)
            applyLinkHighlight(atCharacterIndex: index)
        case .ended, .cancelled, .failed:
            restoreLinkHighlight()
        default:
            break
        }
    }

    /// 命中链接 range 则换高亮色(内部,测试可直接调用)。
    func applyLinkHighlight(atCharacterIndex index: Int) {
        restoreLinkHighlight()
        guard index >= 0, index < textStorage.length,
            let (range, color) = linkRangeAndHighlightColor(atCharacterIndex: index)
        else { return }
        highlightedLinkRange = range
        highlightedLinkOriginalColor = textStorage.attribute(
            .foregroundColor, at: range.location, effectiveRange: nil) as? UIColor
        textStorage.addAttribute(.foregroundColor, value: color, range: range)
    }

    /// 恢复被高亮链接的原色(内部,测试可直接调用)。
    /// range 可能因重渲染过期:钳制到当前文本范围内再写属性,避免越界崩溃。
    func restoreLinkHighlight() {
        guard let range = highlightedLinkRange else {
            highlightedLinkOriginalColor = nil
            return
        }
        let originalColor = highlightedLinkOriginalColor
        highlightedLinkRange = nil
        highlightedLinkOriginalColor = nil
        let clamped = NSIntersectionRange(range, NSRange(location: 0, length: textStorage.length))
        guard clamped.length > 0 else { return }
        textStorage.addAttribute(
            .foregroundColor, value: originalColor ?? style.linkColor, range: clamped)
    }

    private func linkRangeAndHighlightColor(atCharacterIndex index: Int) -> (NSRange, UIColor)? {
        var effective = NSRange()
        guard textStorage.attribute(
            .link, at: index, longestEffectiveRange: &effective,
            in: NSRange(location: 0, length: textStorage.length)) != nil
        else { return nil }
        let highlight = (textStorage.attribute(
            NSAttributedString.Key(rawValue: CMKLinkHighlightColorAttribute),
            at: index, effectiveRange: nil) as? UIColor) ?? style.linkHighlightColor
        return (effective, highlight)
    }

    public override func layoutSubviews() {
        super.layoutSubviews()
        let width = EmbeddedViewManager.contentWidth(of: self)
        if shouldRerender(forWidth: width) {
            renderActiveContent()  // 宽度变化:重建附件宽度与表格列宽;install 内已定位
        }
        // 渲染在途期间也持续定位旧嵌入视图(过渡位置),避免停留在过期坐标
        embeddedViewManager.layoutViews()
    }

    /// 宽度变化时是否需要重渲染(内部,测试可直接调用):
    /// 有效宽度、与上次渲染宽度不同、同宽渲染非在途、当前内容非空。markdown/html 一致。
    func shouldRerender(forWidth width: CGFloat) -> Bool {
        guard width > 0 else { return false }
        guard abs(width - lastRenderedWidth) > 0.5 else { return false }
        guard abs(width - inFlightRenderWidth) > 0.5 else { return false }
        switch activeContent {
        case .markdown: return !markdown.isEmpty
        case .html: return !html.isEmpty
        }
    }

    private func renderActiveContent() {
        switch activeContent {
        case .markdown: renderMarkdown()
        case .html: renderHtml()
        }
    }

    /// 每次渲染入口统一作废旧渲染(同步/异步一致):
    /// 代际 +1 使在途异步结果失效,并取消在途任务、清除在途宽度标记。
    private func beginNewRender() {
        renderGeneration += 1
        inFlightRenderWidth = 0
        renderTask?.cancel()
        renderTask = nil
    }

    private func renderMarkdown() {
        beginNewRender()
        let width = effectiveContentWidth()

        if rendersAsynchronously {
            let generation = renderGeneration
            let markdownSnapshot = markdown
            // 快照拷贝:后台线程全程只读快照,避免与主线程并发修改 style 竞争
            let styleSnapshot = style.copy() as! MarkdownStyle
            inFlightRenderWidth = width
            renderTask = Task.detached(priority: .userInitiated) { [weak self] in
                guard !Task.isCancelled else { return }
                let document = Self.parser.parse(markdownSnapshot)
                guard !Task.isCancelled else { return }
                let result = AttributedStringRenderer(style: styleSnapshot, contentWidth: width)
                    .renderResult(document)
                await MainActor.run {
                    guard let self, generation == self.renderGeneration else { return }
                    self.inFlightRenderWidth = 0
                    self.lastRenderedWidth = width
                    self.restoreLinkHighlight()
                    self.attributedText = result.string
                    self.embeddedContents = result.embeddedContents
                    self.embeddedViewManager.install(contents: result.embeddedContents, in: self) { [weak self] content in
                        guard let self else { return UIView() }
                        return self.makeEmbeddedView(for: content)
                    }
                    HTMLRemoteImageLoader.loadRemoteImages(in: self, loader: self.imageLoader)
                }
            }
            return
        }

        let document = Self.parser.parse(markdown)
        lastRenderedWidth = width
        let result = AttributedStringRenderer(style: style, contentWidth: width)
            .renderResult(document)
        restoreLinkHighlight()
        attributedText = result.string
        embeddedContents = result.embeddedContents
        embeddedViewManager.install(contents: embeddedContents, in: self) { [weak self] content in
            guard let self else { return UIView() }
            return self.makeEmbeddedView(for: content)
        }
        HTMLRemoteImageLoader.loadRemoteImages(in: self, loader: imageLoader)
    }

    /// 文本可用宽度;视图尚未布局时回退 320。
    private func effectiveContentWidth() -> CGFloat {
        let width = EmbeddedViewManager.contentWidth(of: self)
        return width > 0 ? width : 320
    }

    /// HTML 直接渲染:经内化 HTMLAttributedStringBuilder,样式映射同 markdown 路径。
    private func renderHtml() {
        beginNewRender()
        // HTML 路径不产生嵌入内容;清理可能存在的旧嵌入视图
        embeddedContents = []
        embeddedViewManager.removeAll()
        let width = effectiveContentWidth()
        var options = Self.htmlOptions(for: style)
        // 约束图片等附件不超过文本宽度(行为对齐 CMKCoreText demo)
        options[CMKMaxImageSize] = NSValue(
            cgSize: CGSize(width: width, height: 100_000))

        if rendersAsynchronously {
            let generation = renderGeneration
            let htmlSnapshot = html
            inFlightRenderWidth = width
            renderTask = Task.detached(priority: .userInitiated) { [weak self] in
                guard !Task.isCancelled else { return }
                var produced: NSAttributedString?
                if let data = htmlSnapshot.data(using: .utf8),
                    let builder = HTMLAttributedStringBuilder(html: data, options: options),
                    let rendered = await builder.generatedAttributedString()
                {
                    let final = NSMutableAttributedString(attributedString: rendered)
                    HTMLAttachmentLinkInjector.inject(into: final)
                    produced = final
                }
                await MainActor.run {
                    guard let self, generation == self.renderGeneration else { return }
                    self.inFlightRenderWidth = 0
                    self.lastRenderedWidth = width
                    self.restoreLinkHighlight()
                    if let produced {
                        self.attributedText = produced
                    } else {
                        self.attributedText = NSAttributedString(
                            string: self.html,
                            attributes: [.font: self.style.bodyFont, .foregroundColor: self.style.textColor])
                    }
                    HTMLRemoteImageLoader.loadRemoteImages(in: self, loader: self.imageLoader)
                }
            }
            return
        }

        lastRenderedWidth = width
        guard let data = html.data(using: .utf8),
            let builder = HTMLAttributedStringBuilder(html: data, options: options),
            let rendered = builder.generatedAttributedString()
        else {
            restoreLinkHighlight()
            attributedText = NSAttributedString(
                string: html,
                attributes: [.font: style.bodyFont, .foregroundColor: style.textColor])
            return
        }
        let final = NSMutableAttributedString(attributedString: rendered)
        HTMLAttachmentLinkInjector.inject(into: final)
        restoreLinkHighlight()
        attributedText = final
        HTMLRemoteImageLoader.loadRemoteImages(in: self, loader: imageLoader)
    }

    /// HTML 渲染选项:MarkdownStyle 基础样式映射(与 AttributedStringRenderer 的 htmlOptions 一致);
    /// baseURL 默认主 bundle,使 <img> 相对路径可解析到 app 资源。
    static func htmlOptions(for style: MarkdownStyle) -> [String: Any] {
        [
            CMKDefaultFontFamily: style.bodyFont.familyName,
            CMKDefaultFontSize: Double(style.bodyFont.pointSize),
            CMKDefaultTextColor: style.textColor,
            CMKDefaultLinkColor: style.linkColor,
            CMKDefaultLinkHighlightColor: style.linkHighlightColor,
            NSBaseURLDocumentOption: Bundle.main.resourceURL as Any,
            CMKWillFlushBlockCallBack: flushTallAttachments as HTMLAttributedStringBuilderWillFlushCallback,
        ]
    }

    /// 超过 2 倍字号的行内附件(大图/视频)改写为块级并撑开行高;
    /// 行为对齐 CMKCoreText demo 的 CMKWillFlushBlockCallBack 用法。
    static let flushTallAttachments: @Sendable (HTMLElement) -> Void = { element in
        for child in element.children {
            guard let childElement = child as? HTMLElement,
                childElement.displayStyle == .inline,
                let attachment = childElement.textAttachment,
                attachment.displaySize.height > 2.0 * childElement.fontDescriptor.pointSize
            else { continue }
            childElement.displayStyle = .block
            childElement.paragraphStyle.minimumLineHeight = attachment.displaySize.height
            childElement.paragraphStyle.maximumLineHeight = attachment.displaySize.height
        }
    }

    /// 工厂:自定义(Swift 闭包 → OC delegate)优先,否则内置视图并接线回调。
    private func makeEmbeddedView(for content: EmbeddedContent) -> UIView {
        switch content.kind {
        case .table(let model):
            let view = tableViewProvider?(model)
                ?? embeddedDelegate?.markdownView?(self, viewForTable: model)
                ?? MarkdownTableView(model: model, style: style)
            (view as? MarkdownTableView)?.onLinkTap = { [weak self] url in
                self?.openLink(url)
            }
            return view
        case .image(let model):
            let view = imageViewProvider?(model)
                ?? embeddedDelegate?.markdownView?(self, viewForImage: model)
                ?? MarkdownImageView(model: model, style: style, loader: imageLoader)
            (view as? MarkdownImageView)?.onTap = { [weak self] in
                self?.notifyImageTap(model)
            }
            return view
        }
    }

    /// 表格内链接:复用正文链接通道;未处理则系统打开(与正文默认行为对齐)。
    private func openLink(_ url: URL) {
        if let onLinkTap, onLinkTap(url) { return }
        if let handled = linkDelegate?.markdownView?(self, shouldOpenURL: url), handled { return }
        UIApplication.shared.open(url)
    }

    private func notifyImageTap(_ model: MarkdownImageModel) {
        if let onImageTap {
            onImageTap(model.url, model.altText)
        } else {
            embeddedDelegate?.markdownView?(self, didTapImageWithURL: model.url, altText: model.altText)
        }
    }
}

extension MarkdownView: UITextViewDelegate {
    public func textView(
        _ textView: UITextView,
        shouldInteractWith url: URL,
        in characterRange: NSRange,
        interaction: UITextItemInteraction
    ) -> Bool {
        if let onLinkTap {
            return !onLinkTap(url)
        }
        if let handled = linkDelegate?.markdownView?(self, shouldOpenURL: url) {
            return !handled
        }
        return true
    }
}
#endif
