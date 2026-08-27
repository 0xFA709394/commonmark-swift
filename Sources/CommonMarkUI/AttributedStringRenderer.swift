#if canImport(UIKit)
import UIKit
#if !COCOAPODS
import CommonMark
import CommonMarkExtTaskListItems
import CommonMarkExtFootnotes
import CommonMarkExtGFMAlerts
import CommonMarkExtGFMStrikethrough
import CommonMarkExtGFMTables
import CommonMarkExtImageAttributes
import CommonMarkExtIns
import CommonMarkExtYAMLFrontMatter
#endif

/// AST → NSAttributedString 渲染器(内部)。样式栈:进入行内节点 push 属性,离开 pop,
/// 嵌套(粗体内斜体)经 UIFontDescriptor symbolicTraits 叠加。
final class AttributedStringRenderer: AbstractVisitor {

    private let style: MarkdownStyle
    private var output = NSMutableAttributedString()
    /// 文本可用宽度(由 MarkdownView 传入,决定附件占位宽度)。
    private let contentWidth: CGFloat
    private var embeddedContents: [EmbeddedContent] = []
    /// 行内片段渲染模式(表格单元格):图片退化为 alt 文本,不产生嵌入内容。
    private var isRenderingFragment = false
    private var attributeStack: [[NSAttributedString.Key: Any]] = []
    private var currentAttributes: [NSAttributedString.Key: Any]
    private var listStack: [ListContext] = []
    private var quoteDepth = 0
    /// 列表 marker 的起始位置:ListItem 追加 marker 前记录,下一个块级节点消费,
    /// 使 paragraphStyle 覆盖完整段落(含 marker 前缀与结尾换行,避免 TextKit 修正时丢弃)。
    private var pendingMarkerStart: Int?
    private var footnoteNumbers: [String: Int] = [:]
    private var footnoteOrder: [String] = []
    private var footnoteDefinitions: [String: FootnoteDefinition] = [:]

    private struct ListContext {
        let ordered: Bool
        var nextIndex: Int
    }

    init(style: MarkdownStyle, contentWidth: CGFloat = 320) {
        self.style = style
        self.contentWidth = contentWidth
        self.currentAttributes = [
            .font: style.bodyFont,
            .foregroundColor: style.textColor,
        ]
        super.init()
    }

    func render(_ node: Node) -> NSAttributedString {
        renderResult(node).string
    }

    func renderResult(_ node: Node) -> MarkdownRenderResult {
        collectFootnotes(node)
        node.accept(self)
        renderFootnoteDefinitions()
        trimTrailingNewlines()
        return MarkdownRenderResult(string: output, embeddedContents: embeddedContents)
    }

    // MARK: - 属性栈

    private func pushAttributes(_ overrides: [NSAttributedString.Key: Any]) {
        attributeStack.append(currentAttributes)
        for (key, value) in overrides { currentAttributes[key] = value }
    }

    private func popAttributes() {
        currentAttributes = attributeStack.removeLast()
    }

    private var currentFont: UIFont {
        currentAttributes[.font] as? UIFont ?? style.bodyFont
    }

    private func append(_ string: String) {
        output.append(NSAttributedString(string: string, attributes: currentAttributes))
    }

    private func append(_ string: String, overrides: [NSAttributedString.Key: Any]) {
        var attrs = currentAttributes
        for (key, value) in overrides { attrs[key] = value }
        output.append(NSAttributedString(string: string, attributes: attrs))
    }

    static func fontByAddingTraits(_ traits: UIFontDescriptor.SymbolicTraits, to font: UIFont) -> UIFont {
        let combined = font.fontDescriptor.symbolicTraits.union(traits)
        guard let descriptor = font.fontDescriptor.withSymbolicTraits(combined) else { return font }
        return UIFont(descriptor: descriptor, size: font.pointSize)
    }

    // MARK: - 块级收尾

    // MARK: - HTML 路径

    /// 段落到 HTMLAttributedStringBuilder 的选项:基础样式映射自 MarkdownStyle/当前属性栈;
    /// baseURL 默认主 bundle,使 <img> 相对路径可解析到 app 资源。
    private func htmlOptions() -> [String: Any] {
        [
            CMKDefaultFontFamily: currentFont.familyName,
            CMKDefaultFontSize: Double(currentFont.pointSize),
            CMKDefaultTextColor: currentAttributes[.foregroundColor] ?? style.textColor,
            CMKDefaultLinkColor: style.linkColor,
            CMKDefaultLinkHighlightColor: style.linkHighlightColor,
            NSBaseURLDocumentOption: Bundle.main.resourceURL as Any,
            // 约束图片等附件不超过文本宽度(行为对齐 MarkdownView.html 路径)
            CMKMaxImageSize: NSValue(cgSize: CGSize(width: max(contentWidth, 1), height: 100_000)),
            CMKWillFlushBlockCallBack: MarkdownView
                .flushTallAttachments as HTMLAttributedStringBuilderWillFlushCallback,
        ]
    }

    /// 判断子孙中是否含 HtmlInline(含 HtmlInline 的段落/标题走 HTML 路径)。
    private func containsHtmlInline(_ node: Node) -> Bool {
        if node is HtmlInline { return true }
        var child = node.firstChild
        while let current = child {
            if containsHtmlInline(current) { return true }
            child = current.next
        }
        return false
    }

    /// 追加 builder 产物,裁掉末尾多余换行(收尾换行由段落逻辑统一负责)。
    private func appendBuilderOutput(_ rendered: NSAttributedString) {
        let content = NSMutableAttributedString(attributedString: rendered)
        while content.length > 0, content.string.hasSuffix("\n") {
            content.deleteCharacters(in: NSRange(location: content.length - 1, length: 1))
        }
        HTMLAttachmentLinkInjector.inject(into: content)
        output.append(content)
    }

    /// 行内容含 HTML 的段落/标题:序列化为 HTML 后由 builder 构建;失败回退原生路径。
    private func renderInlineContentAsHtml(_ parent: Node) {
        let html = HtmlInlineSerializer.serialize(childrenOf: parent, footnoteNumbers: footnoteNumbers)
        guard let data = html.data(using: .utf8),
            let builder = HTMLAttributedStringBuilder(html: data, options: htmlOptions()),
            let rendered = builder.generatedAttributedString()
        else {
            visitChildren(parent)
            return
        }
        appendBuilderOutput(rendered)
    }

    private var blockIndent: CGFloat {
        CGFloat(listStack.count) * 20 + CGFloat(quoteDepth) * style.quoteIndent
    }

    private func makeParagraphStyle(indent: CGFloat) -> NSMutableParagraphStyle {
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = style.lineSpacing
        paragraph.paragraphSpacing = style.paragraphSpacing
        paragraph.headIndent = indent
        paragraph.firstLineHeadIndent = indent
        return paragraph
    }

    /// 块级节点起始位置(消费列表 marker 前缀)。
    private func blockStart() -> Int {
        let start = pendingMarkerStart ?? output.length
        pendingMarkerStart = nil
        return start
    }

    /// 追加换行并为 [start, 末尾) 范围(含该换行)应用段落样式。
    private func endBlock(start: Int) {
        append("\n")
        if output.length > start {
            output.addAttribute(
                .paragraphStyle, value: makeParagraphStyle(indent: blockIndent),
                range: NSRange(location: start, length: output.length - start))
        }
    }

    private func trimTrailingNewlines() {
        while output.length > 0, output.string.hasSuffix("\n") {
            output.deleteCharacters(in: NSRange(location: output.length - 1, length: 1))
        }
    }

    // MARK: - 块级节点

    override func visit(_ paragraph: Paragraph) {
        let start = blockStart()
        if quoteDepth > 0 {
            append(String(repeating: "▍ ", count: quoteDepth), overrides: [.foregroundColor: style.quoteBarColor])
        }
        if containsHtmlInline(paragraph) {
            renderInlineContentAsHtml(paragraph)
        } else {
            visitChildren(paragraph)
        }
        endBlock(start: start)
    }

    override func visit(_ heading: Heading) {
        let start = blockStart()
        // headingFonts 是公开可变属性:数量可能不足 6 个,按下标取前必须钳制
        let fonts = style.headingFonts
        let font = fonts.isEmpty ? style.bodyFont : fonts[min(max(0, heading.level - 1), fonts.count - 1)]
        pushAttributes([.font: font])
        if containsHtmlInline(heading) {
            renderInlineContentAsHtml(heading)
        } else {
            visitChildren(heading)
        }
        popAttributes()
        endBlock(start: start)
    }

    override func visit(_ fencedCodeBlock: FencedCodeBlock) {
        renderCodeBlock(fencedCodeBlock.literal ?? "")
    }

    override func visit(_ indentedCodeBlock: IndentedCodeBlock) {
        renderCodeBlock(indentedCodeBlock.literal ?? "")
    }

    private func renderCodeBlock(_ literal: String) {
        let start = blockStart()
        var text = literal
        while text.hasSuffix("\n") { text.removeLast() }
        pushAttributes([.font: style.codeFont, .backgroundColor: style.codeBackgroundColor])
        append(text)
        popAttributes()
        endBlock(start: start)
    }

    override func visit(_ thematicBreak: ThematicBreak) {
        let start = blockStart()
        append(String(repeating: "─", count: 24), overrides: [.foregroundColor: style.secondaryTextColor])
        endBlock(start: start)
    }

    // MARK: - 列表与引用

    override func visit(_ bulletList: BulletList) {
        listStack.append(ListContext(ordered: false, nextIndex: 1))
        visitChildren(bulletList)
        listStack.removeLast()
    }

    override func visit(_ orderedList: OrderedList) {
        listStack.append(ListContext(ordered: true, nextIndex: orderedList.markerStartNumber ?? 1))
        visitChildren(orderedList)
        listStack.removeLast()
    }

    override func visit(_ listItem: ListItem) {
        guard let context = listStack.last else {
            visitChildren(listItem)
            return
        }
        let marker: String
        if context.ordered {
            marker = "\(context.nextIndex). "
            listStack[listStack.count - 1].nextIndex += 1
        } else {
            marker = "• "
        }
        pendingMarkerStart = output.length
        append(marker, overrides: [.foregroundColor: style.secondaryTextColor])
        visitChildren(listItem)
        // 空列表项(无子块)没有任何节点消费 pendingMarkerStart:为 marker 行自身收尾,
        // 否则 marker 会与下一个块粘连在同一行,且段落样式范围错位。
        if pendingMarkerStart != nil {
            endBlock(start: blockStart())
        }
    }

    override func visit(_ blockQuote: BlockQuote) {
        quoteDepth += 1
        visitChildren(blockQuote)
        quoteDepth -= 1
    }

    // MARK: - 自定义节点分发(扩展)

    override func visit(_ customNode: CustomNode) {
        switch customNode {
        case let marker as TaskListItemMarker:
            renderTaskListMarker(marker)
        case is ImageAttributes:
            break // 图片尺寸等属性不做视觉处理
        case let strikethrough as Strikethrough:
            pushAttributes([.strikethroughStyle: NSUnderlineStyle.single.rawValue])
            visitChildren(strikethrough)
            popAttributes()
        case let ins as Ins:
            pushAttributes([.underlineStyle: NSUnderlineStyle.single.rawValue])
            visitChildren(ins)
            popAttributes()
        case let reference as FootnoteReference:
            renderFootnoteReference(reference)
        case let inlineFootnote as InlineFootnote:
            visitChildren(inlineFootnote)
        default:
            visitChildren(customNode)
        }
    }

    private func renderTaskListMarker(_ marker: TaskListItemMarker) {
        let image = marker.checked ? style.checkboxCheckedImage : style.checkboxUncheckedImage
        if let image {
            let attachment = NSTextAttachment()
            attachment.image = image
            attachment.bounds = CGRect(x: 0, y: 0, width: currentFont.pointSize, height: currentFont.pointSize)
            output.append(NSAttributedString(attachment: attachment))
            append(" ")
        } else {
            append(marker.checked ? "☑ " : "☐ ")
        }
    }

    // MARK: - 自定义块分发(扩展)

    override func visit(_ customBlock: CustomBlock) {
        switch customBlock {
        case let tableBlock as TableBlock:
            if let model = tableModel(for: tableBlock) {
                appendEmbedded(.table(model))
            }
        case let alert as Alert:
            renderAlert(alert)
        case is FootnoteDefinition, is YamlFrontMatterBlock:
            break // 脚注定义统一在文末渲染;front matter 不渲染正文
        default:
            visitChildren(customBlock)
        }
    }

    // MARK: - 表格(GFMTables,嵌入网格视图)

    /// 提取表格模型(单元格为富文本);表头为空(非法表格)返回 nil。
    func tableModel(for tableBlock: TableBlock) -> MarkdownTableModel? {
        var header: [NSAttributedString] = []
        var alignments: [NSTextAlignment] = []
        var bodyRows: [[NSAttributedString]] = []

        var section = tableBlock.firstChild
        while let node = section {
            if node is TableHead, let row = node.firstChild {
                var cell = row.firstChild
                while let tableCell = cell as? TableCell {
                    header.append(renderInlineFragment(tableCell))
                    alignments.append(Self.textAlignment(for: tableCell.alignment))
                    cell = tableCell.next
                }
            } else if node is TableBody {
                var row = node.firstChild
                while let tableRow = row {
                    var cells: [NSAttributedString] = []
                    var cell = tableRow.firstChild
                    while let tableCell = cell as? TableCell {
                        cells.append(renderInlineFragment(tableCell))
                        cell = tableCell.next
                    }
                    bodyRows.append(cells)
                    row = tableRow.next
                }
            }
            section = node.next
        }
        guard !header.isEmpty else { return nil }
        return MarkdownTableModel(header: header, alignmentValues: alignments, rows: bodyRows)
    }

    static func textAlignment(for alignment: TableCell.Alignment?) -> NSTextAlignment {
        switch alignment {
        case .left: return .left
        case .center: return .center
        case .right: return .right
        case nil: return .natural
        }
    }

    /// 将节点的行内子节点渲染为独立富文本片段(表格单元格用)。
    /// 交换输出缓冲,不影响主输出;片段中的图片退化为 alt 文本。
    func renderInlineFragment(_ parent: Node) -> NSAttributedString {
        let savedOutput = output
        let savedStack = attributeStack
        let savedMarker = pendingMarkerStart
        output = NSMutableAttributedString()
        attributeStack = []
        pendingMarkerStart = nil
        isRenderingFragment = true
        if containsHtmlInline(parent) {
            // 表格 cell 等行内片段含 HtmlInline 时走 HTML 路径,否则字面显示标签
            renderInlineContentAsHtml(parent)
        } else {
            visitChildren(parent)
        }
        isRenderingFragment = false
        let fragment = output
        output = savedOutput
        attributeStack = savedStack
        pendingMarkerStart = savedMarker
        return fragment
    }

    /// 插入嵌入内容占位符(块级,独占一行),并登记到 embeddedContents。
    private func appendEmbedded(_ kind: EmbeddedContent.Kind) {
        let start = blockStart()
        if output.length > 0, !output.string.hasSuffix("\n") {
            append("\n")
        }
        var content = EmbeddedContent(kind: kind)
        let attachment = EmbeddedTextAttachment(contentID: content.id)
        attachment.bounds = CGRect(x: 0, y: 0, width: max(contentWidth - blockIndent, 1), height: 1)
        content.attachment = attachment
        output.append(NSAttributedString(attachment: attachment))
        embeddedContents.append(content)
        endBlock(start: start)
    }

    /// 提取图片模型:URL、alt(排除 ImageAttributes 子节点)、{width=/height=} 属性。
    static func imageModel(for image: Image) -> MarkdownImageModel {
        var width: NSNumber?
        var height: NSNumber?
        var child = image.firstChild
        while let node = child {
            if let attributes = node as? ImageAttributes {
                if let raw = attributes.attributes.get("width"), let value = Double(raw), value > 0 {
                    width = NSNumber(value: value)
                }
                if let raw = attributes.attributes.get("height"), let value = Double(raw), value > 0 {
                    height = NSNumber(value: value)
                }
            }
            child = node.next
        }
        let url = image.destination.flatMap { linkURL(from: $0) }
        return MarkdownImageModel(url: url, altText: altText(of: image), width: width, height: height)
    }

    /// alt 文本:拼接除 ImageAttributes 外的子节点纯文本。
    static func altText(of image: Image) -> String {
        var result = ""
        var child = image.firstChild
        while let node = child {
            if !(node is ImageAttributes) {
                result += plainText(of: node)
            }
            child = node.next
        }
        return result
    }

    /// 提取节点纯文本(alert 标题、图片 alt 提取用)。
    private static func plainText(of node: Node) -> String {
        if let text = node as? Text { return text.literal ?? "" }
        if let code = node as? Code { return code.literal ?? "" }
        var result = ""
        var child = node.firstChild
        while let current = child {
            result += plainText(of: current)
            child = current.next
        }
        return result
    }

    // MARK: - GFM Alerts

    private static let alertColors: [String: UIColor] = [
        "NOTE": .systemBlue,
        "TIP": .systemGreen,
        "IMPORTANT": .systemPurple,
        "WARNING": .systemOrange,
        "CAUTION": .systemRed,
    ]

    private func renderAlert(_ alert: Alert) {
        let color = Self.alertColors[alert.type] ?? style.secondaryTextColor
        var bodyStart: Node? = alert.firstChild
        var titleText: String?
        if let title = bodyStart as? AlertTitle {
            titleText = Self.plainText(of: title)
            bodyStart = title.next
        }
        let title = titleText ?? AlertsExtension.standardTypes[alert.type] ?? alert.type
        append(
            title,
            overrides: [
                .font: Self.fontByAddingTraits(.traitBold, to: currentFont),
                .foregroundColor: color,
            ])
        append("\n")
        quoteDepth += 1 // 内容按引用块样式渲染
        var child = bodyStart
        while let node = child {
            node.accept(self)
            child = node.next
        }
        quoteDepth -= 1
    }

    // MARK: - 脚注(Footnotes)

    private func collectFootnotes(_ node: Node) {
        let collector = FootnoteCollector()
        node.accept(collector)
        footnoteOrder = collector.order
        footnoteDefinitions = collector.definitions
        for (index, label) in footnoteOrder.enumerated() {
            footnoteNumbers[label] = index + 1
        }
    }

    private func renderFootnoteReference(_ reference: FootnoteReference) {
        guard let number = footnoteNumbers[reference.label] else {
            append("[^\(reference.label)]")
            return
        }
        let superscriptFont = UIFont(
            descriptor: currentFont.fontDescriptor, size: currentFont.pointSize * 0.7)
        append(
            "[^\(number)]",
            overrides: [
                .font: superscriptFont,
                .baselineOffset: currentFont.pointSize * 0.3,
            ])
    }

    private func renderFootnoteDefinitions() {
        guard !footnoteOrder.isEmpty else { return }
        let footnoteFont = UIFont(
            descriptor: style.bodyFont.fontDescriptor, size: style.bodyFont.pointSize * 0.85)
        for label in footnoteOrder {
            guard let definition = footnoteDefinitions[label],
                let number = footnoteNumbers[label]
            else { continue }
            append(
                "[^\(number)]: ",
                overrides: [.font: footnoteFont, .foregroundColor: style.secondaryTextColor])
            pushAttributes([.font: footnoteFont])
            visitChildren(definition) // 段落各自补换行
            popAttributes()
        }
    }

    // MARK: - 行内节点

    override func visit(_ text: Text) {
        append(text.literal ?? "")
    }

    override func visit(_ strongEmphasis: StrongEmphasis) {
        pushAttributes([.font: Self.fontByAddingTraits(.traitBold, to: currentFont)])
        visitChildren(strongEmphasis)
        popAttributes()
    }

    override func visit(_ emphasis: Emphasis) {
        pushAttributes([.font: Self.fontByAddingTraits(.traitItalic, to: currentFont)])
        visitChildren(emphasis)
        popAttributes()
    }

    override func visit(_ code: Code) {
        pushAttributes([.font: style.codeFont, .backgroundColor: style.codeBackgroundColor])
        append(code.literal ?? "")
        popAttributes()
    }

    override func visit(_ link: Link) {
        if let destination = link.destination, let url = Self.linkURL(from: destination) {
            pushAttributes([.link: url])
            visitChildren(link)
            popAttributes()
        } else {
            // 非法 URL:不添加 .link,按普通文本显示
            visitChildren(link)
        }
    }

    /// 解析链接 destination;含空白或无法解析视为非法,返回 nil。
    static func linkURL(from destination: String) -> URL? {
        guard !destination.isEmpty,
            destination.rangeOfCharacter(from: .whitespacesAndNewlines) == nil
        else { return nil }
        return URL(string: destination)
    }

    override func visit(_ image: Image) {
        if isRenderingFragment {
            // 表格单元格等行内片段中:退化为 alt 文本
            append(Self.altText(of: image), overrides: [.foregroundColor: style.secondaryTextColor])
            return
        }
        appendEmbedded(.image(Self.imageModel(for: image)))
    }

    override func visit(_ htmlInline: HtmlInline) {
        append(htmlInline.literal ?? "")
    }

    override func visit(_ htmlBlock: HtmlBlock) {
        if let literal = htmlBlock.literal,
            let data = literal.data(using: .utf8),
            let builder = HTMLAttributedStringBuilder(html: data, options: htmlOptions()),
            let rendered = builder.generatedAttributedString()
        {
            _ = blockStart()
            appendBuilderOutput(rendered)
            // 片段内部间距沿用 builder 的 CSS 规则;此处只保证与后续块之间有换行
            if output.length > 0, !output.string.hasSuffix("\n") {
                append("\n")
            }
            return
        }
        // 回退:builder 无法处理时按纯文本原样显示
        let start = blockStart()
        var text = htmlBlock.literal ?? ""
        while text.hasSuffix("\n") { text.removeLast() }
        append(text, overrides: [.foregroundColor: style.secondaryTextColor])
        endBlock(start: start)
    }

    override func visit(_ softLineBreak: SoftLineBreak) {
        append("\n")
    }

    override func visit(_ hardLineBreak: HardLineBreak) {
        append("\n")
    }
}

/// 第一遍遍历收集脚注定义(按文档顺序编号)。
private final class FootnoteCollector: AbstractVisitor {
    var order: [String] = []
    var definitions: [String: FootnoteDefinition] = [:]

    override func visit(_ customBlock: CustomBlock) {
        if let definition = customBlock as? FootnoteDefinition {
            if definitions[definition.label] == nil {
                order.append(definition.label)
                definitions[definition.label] = definition
            }
        } else {
            visitChildren(customBlock)
        }
    }
}
#endif
