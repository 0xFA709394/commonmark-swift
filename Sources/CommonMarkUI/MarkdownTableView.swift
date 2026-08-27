#if canImport(UIKit)
import UIKit

/// 支持链接点击的 UILabel(TextKit 栈镜像排版,命中字符取 .link 属性)。
final class LinkLabel: UILabel {

    var onLinkTap: ((URL) -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = true
        addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(handleTapGesture(_:))))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    @objc private func handleTapGesture(_ recognizer: UITapGestureRecognizer) {
        tap(at: recognizer.location(in: self))
    }

    /// 命中链接则回调(内部;测试可直接调用)。
    func tap(at point: CGPoint) {
        guard let index = characterIndex(for: point),
            let url = attributedText?.attribute(.link, at: index, effectiveRange: nil) as? URL
        else { return }
        onLinkTap?(url)
    }

    /// 点 → 字符索引;文本区域外返回 nil。
    /// UILabel 垂直居中、水平按 textAlignment 分布,需先换算到 TextKit 坐标系。
    func characterIndex(for point: CGPoint) -> Int? {
        guard let attributedText, attributedText.length > 0, bounds.width > 0 else { return nil }
        let textStorage = NSTextStorage(attributedString: attributedText)
        let layoutManager = NSLayoutManager()
        let textContainer = NSTextContainer(size: bounds.size)
        textContainer.lineFragmentPadding = 0
        textContainer.maximumNumberOfLines = numberOfLines
        textContainer.lineBreakMode = lineBreakMode
        layoutManager.addTextContainer(textContainer)
        textStorage.addLayoutManager(layoutManager)

        let usedRect = layoutManager.usedRect(for: textContainer)
        let textOriginX: CGFloat
        switch textAlignment {
        case .center:
            textOriginX = (bounds.width - usedRect.width) / 2
        case .right:
            textOriginX = bounds.width - usedRect.width
        default: // .left/.natural/.justified
            textOriginX = 0
        }
        let textOrigin = CGPoint(x: textOriginX, y: (bounds.height - usedRect.height) / 2)
        let adjusted = CGPoint(
            x: point.x - textOrigin.x + usedRect.origin.x,
            y: point.y - textOrigin.y + usedRect.origin.y)
        guard usedRect.insetBy(dx: -1, dy: -1).contains(adjusted) else { return nil }
        let index = layoutManager.characterIndex(
            for: adjusted, in: textContainer, fractionOfDistanceBetweenInsertionPoints: nil)
        return index < attributedText.length ? index : nil
    }
}

/// 内置表格网格视图:表头加粗底色、边框、列对齐、单元格富文本与链接、超宽横向滚动。
@objc public final class MarkdownTableView: UIView {

    /// 网格布局结果(静态算法产出,供测试断言)。
    struct GridLayout {
        var columnWidths: [CGFloat]
        var rowHeights: [CGFloat]
        var gridSize: CGSize
        var scrollsHorizontally: Bool
    }

    private let model: MarkdownTableModel
    private let style: MarkdownStyle
    private let scrollView = UIScrollView()
    private let contentView = UIView()
    private let headerBackgroundView = UIView()
    private var labels: [[LinkLabel]] = [] // [行][列],第 0 行为表头
    private var borderViews: [UIView] = []
    private var gridLayout: GridLayout?

    /// 单元格链接点击回调(由 MarkdownView 接入链接通道)。
    public var onLinkTap: ((URL) -> Void)?
    /// 高度变化回调(EmbeddedViewSizing;表格高度随宽度确定,不异步变化,保留以遵守协议)。
    public var onSizeChange: (() -> Void)?

    @objc public init(model: MarkdownTableModel, style: MarkdownStyle) {
        self.model = model
        self.style = style
        super.init(frame: .zero)
        commonInit()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    private var columnCount: Int { model.header.count }
    private var rowCount: Int { 1 + model.rows.count }
    private var insetH: CGFloat { style.tableCellPadding }
    private var insetV: CGFloat { style.tableCellPadding / 2 }

    private func commonInit() {
        scrollView.showsHorizontalScrollIndicator = true
        scrollView.showsVerticalScrollIndicator = false
        addSubview(scrollView)
        scrollView.addSubview(contentView)

        headerBackgroundView.backgroundColor = style.tableHeaderBackgroundColor
        contentView.addSubview(headerBackgroundView)

        labels.append(model.header.enumerated().map { index, text in
            // alignmentValues 由 alignments compactMap 而来,非法 rawValue(如 ObjC 传入)
            // 会被丢弃而缩短数组;与数据行同样做边界防护
            makeLabel(
                Self.boldedHeaderText(text, style: style),
                alignment: index < model.alignmentValues.count ? model.alignmentValues[index] : .natural)
        })
        for row in model.rows {
            labels.append(row.enumerated().map { index, text in
                makeLabel(
                    text,
                    alignment: index < model.alignmentValues.count ? model.alignmentValues[index] : .natural)
            })
        }

        // 边框:(列数+1) 条竖线 + (行数+1) 条横线
        for _ in 0..<(columnCount + 1 + rowCount + 1) {
            let border = UIView()
            border.backgroundColor = style.tableBorderColor
            contentView.addSubview(border)
            borderViews.append(border)
        }
    }

    private func makeLabel(_ text: NSAttributedString, alignment: NSTextAlignment) -> LinkLabel {
        let label = LinkLabel()
        label.attributedText = text
        label.numberOfLines = 0
        label.lineBreakMode = .byWordWrapping
        label.textAlignment = alignment == .natural ? .left : alignment
        label.onLinkTap = { [weak self] url in self?.onLinkTap?(url) }
        contentView.addSubview(label)
        return label
    }

    /// 表头富文本整体加粗(逐 run 叠加 trait,保留行内代码等原有字体)。
    /// 静态方法:computeLayout 测量与 label 展示必须使用同一份加粗文本,保证量宽一致。
    static func boldedHeaderText(_ text: NSAttributedString, style: MarkdownStyle) -> NSAttributedString {
        let result = NSMutableAttributedString(attributedString: text)
        result.enumerateAttribute(.font, in: NSRange(location: 0, length: result.length)) { value, range, _ in
            let font = (value as? UIFont) ?? style.bodyFont
            result.addAttribute(
                .font, value: AttributedStringRenderer.fontByAddingTraits(.traitBold, to: font),
                range: range)
        }
        return result
    }

    // MARK: - 布局算法(两遍:先量宽,再按列宽量高)

    static func computeLayout(
        model: MarkdownTableModel, style: MarkdownStyle, containerWidth: CGFloat
    ) -> GridLayout {
        let insetH = style.tableCellPadding
        let insetV = style.tableCellPadding / 2
        let border = style.tableBorderWidth
        let columnCount = model.header.count
        // 表头按加粗后的文本测量(与展示一致)
        let allRows = [model.header.map { boldedHeaderText($0, style: style) }] + model.rows

        // 1. 每列理想宽(最宽单元格)与最小宽(最长单词)
        var ideal = [CGFloat](repeating: 0, count: columnCount)
        var minimum = [CGFloat](repeating: 0, count: columnCount)
        for row in allRows {
            for c in 0..<min(columnCount, row.count) {
                let cellText = row[c]
                let fullWidth = ceil(
                    cellText.boundingRect(
                        with: CGSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude),
                        options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil
                    ).width)
                ideal[c] = max(ideal[c], fullWidth + insetH * 2)
                minimum[c] = max(minimum[c], longestWordWidth(of: cellText) + insetH * 2)
            }
        }

        // 2. 列宽分配:窄表等比拉伸至容器宽;超宽先压缩到最小宽,仍超宽则横向滚动
        let bordersWidth = border * CGFloat(columnCount + 1)
        let available = max(containerWidth - bordersWidth, 1)
        let idealTotal = ideal.reduce(0, +)
        var widths: [CGFloat]
        var scrolls = false
        if idealTotal <= available {
            let scale = idealTotal > 0 ? available / idealTotal : 1
            widths = ideal.map { $0 * scale }
        } else {
            let scale = available / idealTotal
            widths = (0..<columnCount).map { max(minimum[$0], ideal[$0] * scale) }
            if widths.reduce(0, +) > available { scrolls = true }
        }

        // 3. 行高:该列宽下单元格文本高度的最大值
        var rowHeights: [CGFloat] = []
        for row in allRows {
            var height: CGFloat = 0
            for c in 0..<min(columnCount, row.count) {
                let textHeight = ceil(
                    row[c].boundingRect(
                        with: CGSize(
                            width: max(widths[c] - insetH * 2, 1),
                            height: CGFloat.greatestFiniteMagnitude),
                        options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil
                    ).height)
                height = max(height, textHeight + insetV * 2)
            }
            rowHeights.append(height)
        }

        let gridWidth = widths.reduce(0, +) + bordersWidth
        let gridHeight = rowHeights.reduce(0, +) + border * CGFloat(rowHeights.count + 1)
        return GridLayout(
            columnWidths: widths, rowHeights: rowHeights,
            gridSize: CGSize(width: max(gridWidth, containerWidth), height: gridHeight),
            scrollsHorizontally: scrolls)
    }

    /// 最长单词宽度(逐词按所在位置的属性测量)。
    private static func longestWordWidth(of text: NSAttributedString) -> CGFloat {
        var longest: CGFloat = 0
        (text.string as NSString).enumerateSubstrings(
            in: NSRange(location: 0, length: text.length), options: .byWords
        ) { substring, range, _, _ in
            guard let substring else { return }
            let attributes = text.attributes(at: range.location, effectiveRange: nil)
            let width = ceil(NSAttributedString(string: substring, attributes: attributes).size().width)
            longest = max(longest, width)
        }
        return longest
    }

    // MARK: - 布局

    public override func layoutSubviews() {
        super.layoutSubviews()
        guard let layout = gridLayout else { return }
        let border = style.tableBorderWidth
        scrollView.frame = bounds
        scrollView.contentSize = layout.gridSize
        scrollView.isScrollEnabled = layout.scrollsHorizontally
        contentView.frame = CGRect(origin: .zero, size: layout.gridSize)

        headerBackgroundView.frame = CGRect(
            x: 0, y: 0, width: layout.gridSize.width,
            height: (layout.rowHeights.first ?? 0) + border)

        var y = border
        for r in 0..<labels.count {
            var x = border
            // 某行单元格可能多于表头列数(公开模型不保证一致);列宽数组以表头为准,须钳制
            for c in 0..<min(labels[r].count, layout.columnWidths.count) {
                labels[r][c].frame = CGRect(
                    x: x + insetH, y: y + insetV,
                    width: max(layout.columnWidths[c] - insetH * 2, 1),
                    height: max(layout.rowHeights[r] - insetV * 2, 1))
                x += layout.columnWidths[c] + border
            }
            y += layout.rowHeights[r] + border
        }

        var index = 0
        var borderX: CGFloat = 0
        for c in 0...columnCount {
            borderViews[index].frame = CGRect(x: borderX, y: 0, width: border, height: layout.gridSize.height)
            if c < columnCount { borderX += layout.columnWidths[c] + border }
            index += 1
        }
        var borderY: CGFloat = 0
        for r in 0...rowCount {
            borderViews[index].frame = CGRect(x: 0, y: borderY, width: layout.gridSize.width, height: border)
            if r < rowCount { borderY += layout.rowHeights[r] + border }
            index += 1
        }
    }

    // MARK: - 测试钩子

    var labelCountForTesting: Int { labels.reduce(0) { $0 + $1.count } }
    var borderCountForTesting: Int { borderViews.count }
    func headerLabelAttributedTextForTesting(at column: Int) -> NSAttributedString? {
        labels.first?[column].attributedText
    }
}

extension MarkdownTableView: EmbeddedViewSizing {
    public func preferredHeight(forWidth width: CGFloat) -> CGFloat {
        let layout = Self.computeLayout(model: model, style: style, containerWidth: width)
        gridLayout = layout
        setNeedsLayout()
        return layout.gridSize.height
    }
}
#endif
