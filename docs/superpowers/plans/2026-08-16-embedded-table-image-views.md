# MarkdownView 表格/图片内嵌自定义视图实现计划

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 将 MarkdownView 中 GFM 表格与图片节点的渲染,从 ASCII 文本/小图标占位改为在 UITextView 中嵌入原生自定义视图(网格表格视图 + 异步加载图片视图),并提供工厂钩子供接入方替换。

**Architecture:** TextKit 1 附件占位 + 手动子视图定位:渲染器把表格/图片渲染为携带 contentID 的 NSTextAttachment 占位符并产出内容模型;EmbeddedViewManager 经 layoutManager 几何换算把对应 UIView 贴到 UITextView 上,图片异步加载完成后回填附件高度触发局部重排。

**Tech Stack:** Swift 5.9 / UIKit(iOS 16+,`#if canImport(UIKit)`)/ XCTest。

**设计文档:** `docs/superpowers/specs/2026-08-16-embedded-table-image-views-design.md`(已确认)。

**测试命令(iOS 模拟器;CommonMarkUI 全部代码在 `#if canImport(UIKit)` 内,macOS 下 `swift test` 不涉及):**

```bash
xcodebuild test -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:CommonMarkUITests 2>&1 | grep -E "error:|Executed|failed" | tail -10
```

单测试类加 `/<ClassName>`。新增源码/测试文件会被 Xcode 工程的 PBXFileSystemSynchronizedRootGroup 自动收编,无需改工程文件。

> **⚠️ 提交注意:** 仓库当前有一批与本任务无关的**已暂存**文件(TestDemos、xcscheme 等)。所有 commit 必须带路径限定 `git commit -m "..." -- <paths>`,切勿裸 `git commit -a` / 裸 `git commit`(会裹挟无关文件)。

---

### Task 1: EmbeddedContent.swift —— 内容模型 + 附件子类 + 尺寸协议

**Files:**
- Create: `Sources/CommonMarkUI/EmbeddedContent.swift`
- Test: `Tests/CommonMarkUITests/MarkdownEmbeddedContentTests.swift`

- [ ] **Step 1: 编写失败的测试**

```swift
#if canImport(UIKit)
import XCTest
import UIKit
@testable import CommonMarkUI

final class MarkdownEmbeddedContentTests: XCTestCase {

    func testTableModelStoresValues() {
        let header = [NSAttributedString(string: "H")]
        let rows = [[NSAttributedString(string: "a")]]
        let model = MarkdownTableModel(header: header, alignments: [.left, .natural], rows: rows)
        XCTAssertEqual(model.header.count, 1)
        XCTAssertEqual(model.alignments, [.left, .natural])
        XCTAssertEqual(model.rows.count, 1)
        XCTAssertEqual(model.rows[0][0].string, "a")
    }

    func testImageModelStoresValues() {
        let url = URL(string: "https://example.com/a.png")!
        let model = MarkdownImageModel(url: url, altText: "alt", width: 200, height: nil)
        XCTAssertEqual(model.url, url)
        XCTAssertEqual(model.altText, "alt")
        XCTAssertEqual(model.width, 200)
        XCTAssertNil(model.height)
    }

    func testAttachmentArchiveRoundTripPreservesContentID() {
        let id = UUID()
        let attachment = EmbeddedTextAttachment(contentID: id)
        let data = NSKeyedArchiver.archivedData(withRootObject: attachment)
        let decoded = NSKeyedUnarchiver.unarchiveObject(with: data) as? EmbeddedTextAttachment
        XCTAssertEqual(decoded?.contentID, id)
    }
}
#endif
```

- [ ] **Step 2: 运行测试确认失败**

Run: `xcodebuild test -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:CommonMarkUITests/MarkdownEmbeddedContentTests 2>&1 | grep -E "error:|failed" | head -5`
Expected: BUILD FAILED,error 类似 "cannot find 'MarkdownTableModel' in scope"

- [ ] **Step 3: 实现 EmbeddedContent.swift**

```swift
#if canImport(UIKit)
import UIKit

/// 表格内容模型(Swift/OC 均可用)。
@objc public final class MarkdownTableModel: NSObject {

    /// 表头单元格(富文本,保留行内样式与链接)。
    @objc public let header: [NSAttributedString]
    /// 每列对齐方式;.natural 表示 markdown 未指定。
    @objc public let alignments: [NSTextAlignment]
    /// 数据行(每行单元格数可能少于表头)。
    @objc public let rows: [[NSAttributedString]]

    @objc public init(header: [NSAttributedString], alignments: [NSTextAlignment], rows: [[NSAttributedString]]) {
        self.header = header
        self.alignments = alignments
        self.rows = rows
        super.init()
    }
}

/// 图片内容模型(Swift/OC 均可用)。
@objc public final class MarkdownImageModel: NSObject {

    /// 图片 URL;destination 非法(含空白/无法解析)时为 nil。
    @objc public let url: URL?
    /// alt 文本。
    @objc public let altText: String
    /// ImageAttributes 扩展 `{width=}` 指定值(仅纯数字生效)。
    @objc public let width: CGFloat?
    /// ImageAttributes 扩展 `{height=}` 指定值(仅纯数字生效)。
    @objc public let height: CGFloat?

    @objc public init(url: URL?, altText: String, width: CGFloat?, height: CGFloat?) {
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
    let contentID: UUID

    init(contentID: UUID) {
        self.contentID = contentID
        super.init(data: nil, ofType: nil)
    }

    /// 支持拷贝/粘贴板归档(UITextView 可复制选中附件)。
    required init?(coder: NSCoder) {
        if let string = coder.decodeObject(forKey: "contentID") as? String,
            let id = UUID(uuidString: string)
        {
            contentID = id
        } else {
            contentID = UUID()
        }
        super.init(coder: coder)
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
```

- [ ] **Step 4: 运行测试确认通过**

Run: `xcodebuild test -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:CommonMarkUITests/MarkdownEmbeddedContentTests 2>&1 | grep -E "error:|Executed|failed" | tail -5`
Expected: "Executed 3 tests, 0 failures"

- [ ] **Step 5: Commit**

```bash
git add Sources/CommonMarkUI/EmbeddedContent.swift Tests/CommonMarkUITests/MarkdownEmbeddedContentTests.swift && git commit -m "feat(ui): add embedded content models and attachment placeholder" -- Sources/CommonMarkUI/EmbeddedContent.swift Tests/CommonMarkUITests/MarkdownEmbeddedContentTests.swift
```

---

### Task 2: MarkdownStyle 新成员

**Files:**
- Modify: `Sources/CommonMarkUI/MarkdownStyle.swift`
- Test: `Tests/CommonMarkUITests/MarkdownStyleTests.swift`

- [ ] **Step 1: 追加失败的测试(MarkdownStyleTests.swift 内)**

```swift
    func testEmbeddedViewStyleDefaults() {
        let style = MarkdownStyle.defaultStyle
        XCTAssertEqual(style.tableBorderColor, .separator)
        XCTAssertGreaterThan(style.tableBorderWidth, 0)
        XCTAssertEqual(style.tableCellPadding, 8)
        XCTAssertEqual(style.tableHeaderBackgroundColor, .secondarySystemBackground)
        XCTAssertEqual(style.imagePlaceholderColor, .secondarySystemBackground)
        XCTAssertEqual(style.imageCornerRadius, 6)
        XCTAssertEqual(style.imagePlaceholderHeight, 120)
        XCTAssertEqual(style.maxImageHeight, 400)
    }
```

- [ ] **Step 2: 运行测试确认失败**

Run: `xcodebuild test -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:CommonMarkUITests/MarkdownStyleTests 2>&1 | grep -E "error:|failed" | head -5`
Expected: BUILD FAILED,error 类似 "value of type 'MarkdownStyle' has no member 'tableBorderWidth'"

- [ ] **Step 3: 实现 MarkdownStyle 新成员**

`Sources/CommonMarkUI/MarkdownStyle.swift` 中,把原有的:

```swift
    /// 表格边框色(预留;文本表渲染不使用)。
    @objc public var tableBorderColor: UIColor
```

替换为:

```swift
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
```

`init()` 中在 `tableBorderColor = .separator` 之后追加:

```swift
        tableBorderWidth = 1 / UIScreen.main.scale
        tableCellPadding = 8
        tableHeaderBackgroundColor = .secondarySystemBackground
        imagePlaceholderColor = .secondarySystemBackground
        imageCornerRadius = 6
        imagePlaceholderHeight = 120
        maxImageHeight = 400
```

- [ ] **Step 4: 运行测试确认通过**

Run: `xcodebuild test -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:CommonMarkUITests/MarkdownStyleTests 2>&1 | grep -E "error:|Executed|failed" | tail -5`
Expected: "Executed 2 tests, 0 failures"

- [ ] **Step 5: Commit**

```bash
git add Sources/CommonMarkUI/MarkdownStyle.swift Tests/CommonMarkUITests/MarkdownStyleTests.swift && git commit -m "feat(ui): add style options for embedded table/image views" -- Sources/CommonMarkUI/MarkdownStyle.swift Tests/CommonMarkUITests/MarkdownStyleTests.swift
```

---

### Task 3: 渲染器图片嵌入 + MarkdownView 最小接线

**Files:**
- Modify: `Sources/CommonMarkUI/AttributedStringRenderer.swift`
- Modify: `Sources/CommonMarkUI/MarkdownView.swift`
- Modify: `Tests/CommonMarkUITests/MarkdownViewLinkImageTests.swift`(适配旧断言)
- Test: `Tests/CommonMarkUITests/MarkdownImageEmbeddedTests.swift`

- [ ] **Step 1: 编写失败的测试(MarkdownImageEmbeddedTests.swift)**

```swift
#if canImport(UIKit)
import XCTest
import UIKit
@testable import CommonMarkUI

final class MarkdownImageEmbeddedTests: XCTestCase {

    private func makeView(_ markdown: String, width: CGFloat = 320) -> MarkdownView {
        let view = MarkdownView(frame: CGRect(x: 0, y: 0, width: width, height: 480), textContainer: nil)
        view.markdown = markdown
        return view
    }

    func testImageProducesEmbeddedContent() {
        let view = makeView("![alt text](img.png)")
        XCTAssertTrue(view.attributedText.string.contains("\u{FFFC}"))
        XCTAssertFalse(view.attributedText.string.contains("alt text")) // alt 不再行内渲染
        XCTAssertEqual(view.embeddedContents.count, 1)
        guard case .image(let model) = view.embeddedContents[0].kind else {
            return XCTFail("应为 image 内容")
        }
        XCTAssertEqual(model.altText, "alt text")
        XCTAssertEqual(model.url, URL(string: "img.png"))
    }

    func testImageWidthHeightAttributesParsed() {
        let view = makeView("![a](https://example.com/a.png){width=200 height=100}")
        guard case .image(let model) = view.embeddedContents.first?.kind else {
            return XCTFail("应为 image 内容")
        }
        XCTAssertEqual(model.width, 200)
        XCTAssertEqual(model.height, 100)
    }

    func testImageInvalidDestinationHasNilURL() {
        let view = makeView("![a](ht tp)")
        guard case .image(let model) = view.embeddedContents.first?.kind else {
            return XCTFail("应为 image 内容")
        }
        XCTAssertNil(model.url)
    }

    func testImageAttachmentOccupiesOwnLine() {
        let view = makeView("前文\n\n![a](img.png)\n\n后文")
        XCTAssertTrue(view.attributedText.string.contains("\n\u{FFFC}\n"))
    }

    func testImageAttachmentWidthIsContentWidth() {
        let view = makeView("![a](img.png)")
        guard let attachment = view.embeddedContents.first?.attachment else {
            return XCTFail("附件应存在")
        }
        // 320 - textContainerInset(8*2) - lineFragmentPadding(5*2) = 294
        XCTAssertEqual(attachment.bounds.width, 294, accuracy: 0.5)
    }
}
#endif
```

同时适配 `MarkdownViewLinkImageTests.swift` 的旧断言——把 `testImageRendersAttachmentAndAltText` 整个替换为:

```swift
    func testImageRendersAttachment() {
        let result = render("![alt text](img.png)")
        XCTAssertTrue(result.string.contains("\u{FFFC}"))
        XCTAssertFalse(result.string.contains("alt text"))
    }
```

- [ ] **Step 2: 运行测试确认失败**

Run: `xcodebuild test -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:CommonMarkUITests/MarkdownImageEmbeddedTests 2>&1 | grep -E "error:|failed" | head -5`
Expected: BUILD FAILED,error 类似 "value of type 'MarkdownView' has no member 'embeddedContents'"

- [ ] **Step 3: 实现渲染器图片嵌入**

`Sources/CommonMarkUI/AttributedStringRenderer.swift`:

1. 属性区(`private let output` 一行附近)——把:

```swift
    private let output = NSMutableAttributedString()
```

改为(`output` 后续任务需可变,本任务一并改):

```swift
    private var output = NSMutableAttributedString()
```

并新增成员:

```swift
    /// 文本可用宽度(由 MarkdownView 传入,决定附件占位宽度)。
    private let contentWidth: CGFloat
    private var embeddedContents: [EmbeddedContent] = []
    /// 行内片段渲染模式(表格单元格):图片退化为 alt 文本,不产生嵌入内容。
    private var isRenderingFragment = false
```

2. init 改为:

```swift
    init(style: MarkdownStyle, contentWidth: CGFloat = 320) {
        self.style = style
        self.contentWidth = contentWidth
        self.currentAttributes = [
            .font: style.bodyFont,
            .foregroundColor: style.textColor,
        ]
        super.init()
    }
```

3. `render(_:)` 改为包装 + 新增 `renderResult`:

```swift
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
```

4. `visit(_ image: Image)` 整体替换为:

```swift
    override func visit(_ image: Image) {
        if isRenderingFragment {
            // 表格单元格等行内片段中:退化为 alt 文本
            append(Self.altText(of: image), overrides: [.foregroundColor: style.secondaryTextColor])
            return
        }
        appendEmbedded(.image(Self.imageModel(for: image)))
    }
```

5. 新增嵌入辅助方法(放在 `plainText(of:)` 附近):

```swift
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
        var width: CGFloat?
        var height: CGFloat?
        var child = image.firstChild
        while let node = child {
            if let attributes = node as? ImageAttributes {
                if let raw = attributes.attributes.get("width"), let value = Double(raw), value > 0 {
                    width = CGFloat(value)
                }
                if let raw = attributes.attributes.get("height"), let value = Double(raw), value > 0 {
                    height = CGFloat(value)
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
```

`Sources/CommonMarkUI/MarkdownView.swift`:

1. 新增成员(放在 `linkDelegate` 声明之后):

```swift
    /// 当前渲染结果中的嵌入内容(内部;测试可访问)。
    private(set) var embeddedContents: [EmbeddedContent] = []
```

2. `renderMarkdown()` 替换为:

```swift
    private func renderMarkdown() {
        let document = Self.parser.parse(markdown)
        let result = AttributedStringRenderer(style: style, contentWidth: effectiveContentWidth())
            .renderResult(document)
        attributedText = result.string
        embeddedContents = result.embeddedContents
    }

    /// 文本可用宽度;视图尚未布局时回退 320。
    private func effectiveContentWidth() -> CGFloat {
        let width = bounds.width
            - textContainerInset.left - textContainerInset.right
            - textContainer.lineFragmentPadding * 2
        return width > 0 ? width : 320
    }
```

- [ ] **Step 4: 运行测试确认通过**

Run: `xcodebuild test -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:CommonMarkUITests/MarkdownImageEmbeddedTests -only-testing:CommonMarkUITests/MarkdownViewLinkImageTests 2>&1 | grep -E "error:|Executed|failed" | tail -5`
Expected: "Executed 13 tests, 0 failures"(5 新增 + 8 旧)

- [ ] **Step 5: Commit**

```bash
git add Sources/CommonMarkUI/AttributedStringRenderer.swift Sources/CommonMarkUI/MarkdownView.swift Tests/CommonMarkUITests/MarkdownImageEmbeddedTests.swift Tests/CommonMarkUITests/MarkdownViewLinkImageTests.swift && git commit -m "feat(ui): render images as embedded attachment placeholders" -- Sources/CommonMarkUI/AttributedStringRenderer.swift Sources/CommonMarkUI/MarkdownView.swift Tests/CommonMarkUITests/MarkdownImageEmbeddedTests.swift Tests/CommonMarkUITests/MarkdownViewLinkImageTests.swift
```

---

### Task 4: 渲染器表格嵌入

**Files:**
- Modify: `Sources/CommonMarkUI/AttributedStringRenderer.swift`
- Modify: `Tests/CommonMarkUITests/MarkdownViewExtensionTests.swift`(适配旧断言)
- Test: `Tests/CommonMarkUITests/MarkdownTableEmbeddedTests.swift`

- [ ] **Step 1: 编写失败的测试(MarkdownTableEmbeddedTests.swift)**

> 注意:CommonMarkUITests 的测试 bundle 只链接 CommonMarkUI 与 CommonMark 两个框架(见 etc/generate-xcodeproj.py),**不能直接 import CommonMarkExtGFMTables 构造 AST**;一律经 MarkdownView 的 markdown 字符串驱动(其 parser 已启用全部扩展)。

```swift
#if canImport(UIKit)
import XCTest
import UIKit
@testable import CommonMarkUI

final class MarkdownTableEmbeddedTests: XCTestCase {

    private func makeView(_ markdown: String) -> MarkdownView {
        let view = MarkdownView(frame: CGRect(x: 0, y: 0, width: 320, height: 480), textContainer: nil)
        view.markdown = markdown
        return view
    }

    private func tableModel(in view: MarkdownView) -> MarkdownTableModel? {
        guard case .table(let model) = view.embeddedContents.first?.kind else { return nil }
        return model
    }

    func testTableProducesEmbeddedContent() {
        let view = makeView("| 名称 | 价格 |\n|:-----|------:|\n| 苹果 | **特价** |")
        XCTAssertTrue(view.attributedText.string.contains("\u{FFFC}"))
        XCTAssertFalse(view.attributedText.string.contains("名称")) // 不再渲染 ASCII 表文本
        XCTAssertEqual(view.embeddedContents.count, 1)
        guard let model = tableModel(in: view) else { return XCTFail("应为 table 内容") }
        XCTAssertEqual(model.header.map(\.string), ["名称", "价格"])
        XCTAssertEqual(model.alignments, [.left, .right])
        XCTAssertEqual(model.rows.count, 1)
        XCTAssertEqual(model.rows[0].map(\.string), ["苹果", "特价"])
    }

    func testTableCellPreservesInlineStyles() {
        let view = makeView("| 名称 | 价格 |\n|:-----|------:|\n| 苹果 | **特价** |")
        guard let model = tableModel(in: view) else { return XCTFail("应为 table 内容") }
        let cell = model.rows[0][1]
        let font = cell.attributes(at: 0, effectiveRange: nil)[.font] as? UIFont
        XCTAssertNotNil(font)
        XCTAssertTrue(font!.fontDescriptor.symbolicTraits.contains(.traitBold))
    }

    func testTableCellPreservesLink() {
        let view = makeView("| 列 |\n|---|\n| [链接](https://example.com) |")
        guard let model = tableModel(in: view) else { return XCTFail("应为 table 内容") }
        let url = model.rows[0][0].attributes(at: 0, effectiveRange: nil)[.link] as? URL
        XCTAssertEqual(url, URL(string: "https://example.com"))
    }

    func testEmptyHeaderCellsStillEmbed() {
        // 表头单元格为空的合法表格仍应嵌入(渲染器的 header.isEmpty 守卫针对畸形 AST)
        let view = makeView("| | |\n|-|-|\n| a | b |")
        guard let model = tableModel(in: view) else { return XCTFail("应为 table 内容") }
        XCTAssertEqual(model.header.map(\.string), ["", ""])
        XCTAssertEqual(model.rows.count, 1)
    }

    func testImageInsideTableCellRendersAsAltText() {
        let view = makeView("| 列 |\n|---|\n| ![备选](img.png) |")
        guard let model = tableModel(in: view) else { return XCTFail("应为 table 内容") }
        XCTAssertEqual(model.rows[0][0].string, "备选")
        XCTAssertEqual(view.embeddedContents.count, 1) // 单元格内图片不产生额外嵌入内容
    }
}
#endif
```

同时适配 `MarkdownViewExtensionTests.swift`:把 `testTablePaddingAndAlignment` 与 `testTableHeaderBoldAndSeparatorLineChar` 两个方法整体替换为:

```swift
    func testTableRendersAsEmbeddedView() {
        let result = render("| Left | Right |\n|:-----|------:|\n| a | b |")
        XCTAssertTrue(result.string.contains("\u{FFFC}"))
        XCTAssertFalse(result.string.contains("| Left |")) // 不再渲染 ASCII 表
        XCTAssertFalse(result.string.contains("─"))
    }
```

- [ ] **Step 2: 运行测试确认失败**

Run: `xcodebuild test -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:CommonMarkUITests/MarkdownTableEmbeddedTests 2>&1 | grep -E "error:|Executed|failed" | tail -5`
Expected: 编译通过但断言失败(表格仍按 ASCII 文本渲染,`embeddedContents` 为空,`￼` 不存在)

- [ ] **Step 3: 实现渲染器表格嵌入**

`Sources/CommonMarkUI/AttributedStringRenderer.swift`:

1. `visit(_ customBlock:)` 中的表格分支,把:

```swift
        case let tableBlock as TableBlock:
            renderTable(tableBlock)
```

替换为:

```swift
        case let tableBlock as TableBlock:
            if let model = tableModel(for: tableBlock) {
                appendEmbedded(.table(model))
            }
```

2. 删除整个 `renderTable(_:)` 方法及其内的 `padded` 局部函数(即 "// MARK: - 表格(GFMTables,等宽文本表)" 一节的原实现)。`plainText(of:)` 保留(alert 标题与 alt 提取仍用)。

3. 新增表格模型提取与行内片段渲染:

```swift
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
        return MarkdownTableModel(header: header, alignments: alignments, rows: bodyRows)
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
        visitChildren(parent)
        isRenderingFragment = false
        let fragment = output
        output = savedOutput
        attributeStack = savedStack
        pendingMarkerStart = savedMarker
        return fragment
    }
```

- [ ] **Step 4: 运行测试确认通过**

Run: `xcodebuild test -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:CommonMarkUITests/MarkdownTableEmbeddedTests -only-testing:CommonMarkUITests/MarkdownViewExtensionTests 2>&1 | grep -E "error:|Executed|failed" | tail -5`
Expected: "Executed 11 tests, 0 failures"(5 新增 + 6 旧)

- [ ] **Step 5: Commit**

```bash
git add Sources/CommonMarkUI/AttributedStringRenderer.swift Tests/CommonMarkUITests/MarkdownTableEmbeddedTests.swift Tests/CommonMarkUITests/MarkdownViewExtensionTests.swift && git commit -m "feat(ui): render GFM tables as embedded content with rich-text cells" -- Sources/CommonMarkUI/AttributedStringRenderer.swift Tests/CommonMarkUITests/MarkdownTableEmbeddedTests.swift Tests/CommonMarkUITests/MarkdownViewExtensionTests.swift
```

---

### Task 5: ImageLoader —— 加载协议 + URLSession 默认实现

**Files:**
- Create: `Sources/CommonMarkUI/ImageLoader.swift`
- Test: `Tests/CommonMarkUITests/MarkdownImageLoaderTests.swift`

- [ ] **Step 1: 编写失败的测试**

```swift
#if canImport(UIKit)
import XCTest
import UIKit
@testable import CommonMarkUI

/// 拦截 URLSession 请求的 mock(不发真实网络请求)。
final class MockURLProtocol: URLProtocol {
    static var requestCount = 0
    static var handler: ((URLRequest) -> Data?)?

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        Self.requestCount += 1
        if let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil) {
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        }
        if let data = Self.handler?(request) {
            client?.urlProtocol(self, didLoad: data)
        }
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}

final class MarkdownImageLoaderTests: XCTestCase {

    private func makePNGData(width: Int = 4, height: Int = 2) -> Data {
        UIGraphicsImageRenderer(size: CGSize(width: width, height: height)).pngData { context in
            UIColor.red.setFill()
            context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        }
    }

    private func makeLoader() -> URLSessionImageLoader {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [MockURLProtocol.self]
        return URLSessionImageLoader(session: URLSession(configuration: configuration))
    }

    override func setUp() {
        super.setUp()
        MockURLProtocol.requestCount = 0
        MockURLProtocol.handler = nil
    }

    func testLoadSuccessReturnsImageOnMainThread() {
        MockURLProtocol.handler = { [weak self] _ in self?.makePNGData() }
        let loader = makeLoader()
        let didLoad = expectation(description: "load")
        loader.loadImage(for: URL(string: "https://example.com/a.png")!) { image in
            XCTAssertNotNil(image)
            XCTAssertTrue(Thread.isMainThread)
            didLoad.fulfill()
        }
        waitForExpectations(timeout: 5)
    }

    func testLoadFailureReturnsNil() {
        MockURLProtocol.handler = { _ in nil }
        let loader = makeLoader()
        let didLoad = expectation(description: "load")
        loader.loadImage(for: URL(string: "https://example.com/b.png")!) { image in
            XCTAssertNil(image)
            didLoad.fulfill()
        }
        waitForExpectations(timeout: 5)
    }

    func testSecondLoadHitsCacheWithoutNewRequest() {
        MockURLProtocol.handler = { [weak self] _ in self?.makePNGData() }
        let loader = makeLoader()
        let url = URL(string: "https://example.com/c.png")!
        let first = expectation(description: "first")
        loader.loadImage(for: url) { image in
            XCTAssertNotNil(image)
            first.fulfill()
        }
        waitForExpectations(timeout: 5)
        let second = expectation(description: "second")
        loader.loadImage(for: url) { image in
            XCTAssertNotNil(image)
            second.fulfill()
        }
        waitForExpectations(timeout: 5)
        XCTAssertEqual(MockURLProtocol.requestCount, 1)
    }
}
#endif
```

- [ ] **Step 2: 运行测试确认失败**

Run: `xcodebuild test -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:CommonMarkUITests/MarkdownImageLoaderTests 2>&1 | grep -E "error:|failed" | head -5`
Expected: BUILD FAILED,error 类似 "cannot find 'URLSessionImageLoader' in scope"

- [ ] **Step 3: 实现 ImageLoader.swift**

```swift
#if canImport(UIKit)
import UIKit

/// 图片加载器(Swift/OC 均可用)。completion 保证在主线程回调;image 为 nil 表示失败。
/// 接入方可包装 Kingfisher/SDWebImage 等替换默认实现。
@objc public protocol MarkdownImageLoader {
    func loadImage(for url: URL, completion: @escaping (UIImage?) -> Void)
}

/// 默认加载器:URLSession + NSCache 内存缓存;同一 URL 并发请求合并为一个任务。
/// 不含磁盘缓存(YAGNI)。
@objc public final class URLSessionImageLoader: NSObject, MarkdownImageLoader {

    @objc public static let shared = URLSessionImageLoader()

    private let cache = NSCache<NSURL, UIImage>()
    private var inflight: [URL: [(UIImage?) -> Void]] = [:]
    private let queue = DispatchQueue(label: "commonmarkui.imageloader")
    private let session: URLSession

    public init(session: URLSession = .shared) {
        self.session = session
        super.init()
    }

    public func loadImage(for url: URL, completion: @escaping (UIImage?) -> Void) {
        if let cached = cache.object(forKey: url as NSURL) {
            DispatchQueue.main.async { completion(cached) }
            return
        }
        queue.async {
            if self.inflight[url] != nil {
                self.inflight[url]?.append(completion)
                return
            }
            self.inflight[url] = [completion]
            self.session.dataTask(with: url) { data, _, _ in
                let image = data.flatMap { UIImage(data: $0) }
                if let image {
                    self.cache.setObject(image, forKey: url as NSURL)
                }
                self.queue.async {
                    let callbacks = self.inflight.removeValue(forKey: url) ?? []
                    DispatchQueue.main.async {
                        for callback in callbacks { callback(image) }
                    }
                }
            }.resume()
        }
    }
}
#endif
```

- [ ] **Step 4: 运行测试确认通过**

Run: `xcodebuild test -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:CommonMarkUITests/MarkdownImageLoaderTests 2>&1 | grep -E "error:|Executed|failed" | tail -5`
Expected: "Executed 3 tests, 0 failures"

- [ ] **Step 5: Commit**

```bash
git add Sources/CommonMarkUI/ImageLoader.swift Tests/CommonMarkUITests/MarkdownImageLoaderTests.swift && git commit -m "feat(ui): add pluggable image loader with URLSession default" -- Sources/CommonMarkUI/ImageLoader.swift Tests/CommonMarkUITests/MarkdownImageLoaderTests.swift
```

---

### Task 6: MarkdownImageView —— 内置图片视图

**Files:**
- Create: `Sources/CommonMarkUI/MarkdownImageView.swift`
- Test: `Tests/CommonMarkUITests/MarkdownImageViewTests.swift`

- [ ] **Step 1: 编写失败的测试**

```swift
#if canImport(UIKit)
import XCTest
import UIKit
@testable import CommonMarkUI

/// 同步桩加载器(协议要求主线程回调,测试直接在主线程同步回调)。
final class StubImageLoader: MarkdownImageLoader {
    var image: UIImage?
    var callCount = 0
    func loadImage(for url: URL, completion: @escaping (UIImage?) -> Void) {
        callCount += 1
        completion(image)
    }
}

final class MarkdownImageViewTests: XCTestCase {

    private let style = MarkdownStyle.defaultStyle

    private func makeImage(width: CGFloat = 4, height: CGFloat = 2) -> UIImage {
        UIGraphicsImageRenderer(size: CGSize(width: width, height: height)).image { context in
            UIColor.red.setFill()
            context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        }
    }

    private func makeModel(
        url: String = "https://example.com/a.png",
        alt: String = "alt",
        width: CGFloat? = nil,
        height: CGFloat? = nil
    ) -> MarkdownImageModel {
        MarkdownImageModel(url: URL(string: url), altText: alt, width: width, height: height)
    }

    // MARK: - 尺寸规则(纯函数)

    func testDisplaySizeBothAttributes() {
        let size = MarkdownImageView.displaySize(
            attributeWidth: 200, attributeHeight: 100,
            loadedImageSize: nil, containerWidth: 320,
            placeholderHeight: 120, maxHeight: 400)
        XCTAssertEqual(size, CGSize(width: 200, height: 100))
    }

    func testDisplaySizeOnlyHeight() {
        let size = MarkdownImageView.displaySize(
            attributeWidth: nil, attributeHeight: 100,
            loadedImageSize: nil, containerWidth: 320,
            placeholderHeight: 120, maxHeight: 400)
        XCTAssertEqual(size, CGSize(width: 320, height: 100))
    }

    func testDisplaySizeOnlyWidthUnloadedUsesPlaceholder() {
        let size = MarkdownImageView.displaySize(
            attributeWidth: 200, attributeHeight: nil,
            loadedImageSize: nil, containerWidth: 320,
            placeholderHeight: 120, maxHeight: 400)
        XCTAssertEqual(size, CGSize(width: 200, height: 120))
    }

    func testDisplaySizeOnlyWidthLoadedScalesByAspect() {
        let size = MarkdownImageView.displaySize(
            attributeWidth: 200, attributeHeight: nil,
            loadedImageSize: CGSize(width: 4, height: 2), containerWidth: 320,
            placeholderHeight: 120, maxHeight: 400)
        XCTAssertEqual(size, CGSize(width: 200, height: 100))
    }

    func testDisplaySizeNoAttributesLoadedFitsContainer() {
        let size = MarkdownImageView.displaySize(
            attributeWidth: nil, attributeHeight: nil,
            loadedImageSize: CGSize(width: 4, height: 2), containerWidth: 320,
            placeholderHeight: 120, maxHeight: 400)
        XCTAssertEqual(size, CGSize(width: 320, height: 160))
    }

    func testDisplaySizeUnloadedUsesPlaceholder() {
        let size = MarkdownImageView.displaySize(
            attributeWidth: nil, attributeHeight: nil,
            loadedImageSize: nil, containerWidth: 320,
            placeholderHeight: 120, maxHeight: 400)
        XCTAssertEqual(size, CGSize(width: 320, height: 120))
    }

    func testDisplaySizeAttributeWidthCappedByContainer() {
        let size = MarkdownImageView.displaySize(
            attributeWidth: 500, attributeHeight: 100,
            loadedImageSize: nil, containerWidth: 320,
            placeholderHeight: 120, maxHeight: 400)
        XCTAssertEqual(size, CGSize(width: 320, height: 100))
    }

    func testDisplaySizeCappedByMaxHeight() {
        let size = MarkdownImageView.displaySize(
            attributeWidth: nil, attributeHeight: nil,
            loadedImageSize: CGSize(width: 1, height: 10), containerWidth: 320,
            placeholderHeight: 120, maxHeight: 400)
        XCTAssertEqual(size, CGSize(width: 320, height: 400))
    }

    // MARK: - 视图行为

    func testLoadSuccessShowsImageAndNotifiesSizeChange() {
        let loader = StubImageLoader()
        loader.image = makeImage()
        let view = MarkdownImageView(model: makeModel(), style: style, loader: loader)
        var sizeChanged = 0
        view.onSizeChange = { sizeChanged += 1 }
        view.load()
        XCTAssertEqual(loader.callCount, 1)
        XCTAssertEqual(sizeChanged, 1)
        XCTAssertFalse(view.imageViewForTesting.isHidden)
        // 加载后高度按宽高比:294 / (4/2) = 147
        XCTAssertEqual(view.preferredHeight(forWidth: 294), 147, accuracy: 0.5)
    }

    func testLoadFailureShowsFailureAndTapRetries() {
        let loader = StubImageLoader() // image = nil → 失败
        let view = MarkdownImageView(model: makeModel(), style: style, loader: loader)
        view.load()
        XCTAssertFalse(view.failureLabelForTesting.isHidden)
        view.handleTap() // 失败态点击 → 重试
        XCTAssertEqual(loader.callCount, 2)
    }

    func testNilURLShowsFailureImmediately() {
        let loader = StubImageLoader()
        let view = MarkdownImageView(
            model: MarkdownImageModel(url: nil, altText: "alt", width: nil, height: nil),
            style: style, loader: loader)
        view.load()
        XCTAssertEqual(loader.callCount, 0) // 无 URL 不发起加载
        XCTAssertFalse(view.failureLabelForTesting.isHidden)
    }

    func testTapOnLoadedImageFiresOnTap() {
        let loader = StubImageLoader()
        loader.image = makeImage()
        let view = MarkdownImageView(model: makeModel(), style: style, loader: loader)
        var tapped = false
        view.onTap = { tapped = true }
        view.handleTap() // 未加载:不触发
        XCTAssertFalse(tapped)
        view.load()
        view.handleTap()
        XCTAssertTrue(tapped)
    }
}
#endif
```

- [ ] **Step 2: 运行测试确认失败**

Run: `xcodebuild test -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:CommonMarkUITests/MarkdownImageViewTests 2>&1 | grep -E "error:|failed" | head -5`
Expected: BUILD FAILED,error 类似 "cannot find 'MarkdownImageView' in scope"

- [ ] **Step 3: 实现 MarkdownImageView.swift**

```swift
#if canImport(UIKit)
import UIKit

/// 内置图片视图:占位 → 加载 → 成功显示 / 失败重试。
/// 高度规则:{width=/height=} 属性 > 宽高比自适应 > 占位高度,受 style.maxImageHeight 封顶。
@objc public final class MarkdownImageView: UIView {

    private enum State {
        case placeholder
        case loading
        case loaded(UIImage)
        case failed
    }

    private let model: MarkdownImageModel
    private let style: MarkdownStyle
    private let loader: any MarkdownImageLoader
    private var state: State = .placeholder

    private let imageView = UIImageView()
    private let placeholderIconView = UIImageView(image: UIImage(systemName: "photo"))
    private let failureLabel = UILabel()

    /// 加载成功后的点击回调。
    var onTap: (() -> Void)?
    /// 高度变化回调(EmbeddedViewSizing)。
    var onSizeChange: (() -> Void)?

    @objc public init(model: MarkdownImageModel, style: MarkdownStyle, loader: any MarkdownImageLoader) {
        self.model = model
        self.style = style
        self.loader = loader
        super.init(frame: .zero)
        commonInit()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    private func commonInit() {
        clipsToBounds = true
        layer.cornerRadius = style.imageCornerRadius
        backgroundColor = style.imagePlaceholderColor

        imageView.contentMode = .scaleAspectFit
        imageView.isHidden = true
        addSubview(imageView)

        placeholderIconView.tintColor = style.secondaryTextColor
        placeholderIconView.contentMode = .center
        addSubview(placeholderIconView)

        failureLabel.text = model.altText.isEmpty
            ? "图片加载失败,点击重试"
            : "\(model.altText)\n加载失败,点击重试"
        failureLabel.font = style.bodyFont
        failureLabel.textColor = style.secondaryTextColor
        failureLabel.textAlignment = .center
        failureLabel.numberOfLines = 0
        failureLabel.isHidden = true
        addSubview(failureLabel)

        addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(handleTapGesture)))
    }

    public override func layoutSubviews() {
        super.layoutSubviews()
        imageView.frame = bounds
        placeholderIconView.frame = bounds
        failureLabel.frame = bounds.insetBy(dx: 8, dy: 8)
    }

    public override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil { load() }
    }

    /// 开始/重新加载(内部;测试可直接调用)。
    func load() {
        switch state {
        case .placeholder, .failed:
            break
        case .loading, .loaded:
            return
        }
        guard let url = model.url else {
            showFailed()
            return
        }
        state = .loading
        loader.loadImage(for: url) { [weak self] image in
            guard let self else { return }
            if let image {
                self.state = .loaded(image)
                self.imageView.image = image
                self.imageView.isHidden = false
                self.placeholderIconView.isHidden = true
                self.failureLabel.isHidden = true
                self.onSizeChange?()
            } else {
                self.showFailed()
            }
        }
    }

    private func showFailed() {
        state = .failed
        placeholderIconView.isHidden = true
        failureLabel.isHidden = false
    }

    /// 点击分发(内部;测试可直接调用):成功 → onTap;失败 → 重试。
    func handleTap() {
        switch state {
        case .loaded:
            onTap?()
        case .failed:
            load()
        case .placeholder, .loading:
            break
        }
    }

    @objc private func handleTapGesture() {
        handleTap()
    }

    // MARK: - 尺寸规则(纯函数)

    /// 显示尺寸:属性尺寸优先,其次宽高比自适应,未加载用占位高度;宽度不超容器,高度封顶 maxHeight。
    static func displaySize(
        attributeWidth: CGFloat?, attributeHeight: CGFloat?,
        loadedImageSize: CGSize?, containerWidth: CGFloat,
        placeholderHeight: CGFloat, maxHeight: CGFloat
    ) -> CGSize {
        let width = min(attributeWidth ?? containerWidth, containerWidth)
        let height: CGFloat
        if let attributeHeight {
            height = attributeHeight
        } else if let loadedImageSize, loadedImageSize.width > 0 {
            height = width * loadedImageSize.height / loadedImageSize.width
        } else {
            height = placeholderHeight
        }
        return CGSize(width: width, height: min(height, maxHeight))
    }

    // MARK: - 测试钩子

    var imageViewForTesting: UIImageView { imageView }
    var failureLabelForTesting: UILabel { failureLabel }
}

extension MarkdownImageView: EmbeddedViewSizing {
    func preferredHeight(forWidth width: CGFloat) -> CGFloat {
        let loadedSize: CGSize?
        if case .loaded(let image) = state {
            loadedSize = image.size
        } else {
            loadedSize = nil
        }
        return Self.displaySize(
            attributeWidth: model.width, attributeHeight: model.height,
            loadedImageSize: loadedSize, containerWidth: width,
            placeholderHeight: style.imagePlaceholderHeight, maxHeight: style.maxImageHeight
        ).height
    }
}
#endif
```

- [ ] **Step 4: 运行测试确认通过**

Run: `xcodebuild test -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:CommonMarkUITests/MarkdownImageViewTests 2>&1 | grep -E "error:|Executed|failed" | tail -5`
Expected: "Executed 12 tests, 0 failures"

- [ ] **Step 5: Commit**

```bash
git add Sources/CommonMarkUI/MarkdownImageView.swift Tests/CommonMarkUITests/MarkdownImageViewTests.swift && git commit -m "feat(ui): add built-in image view with async loading and retry" -- Sources/CommonMarkUI/MarkdownImageView.swift Tests/CommonMarkUITests/MarkdownImageViewTests.swift
```

---

### Task 7: MarkdownTableView —— 内置表格网格视图

**Files:**
- Create: `Sources/CommonMarkUI/MarkdownTableView.swift`
- Test: `Tests/CommonMarkUITests/MarkdownTableViewTests.swift`

- [ ] **Step 1: 编写失败的测试**

```swift
#if canImport(UIKit)
import XCTest
import UIKit
@testable import CommonMarkUI

final class MarkdownTableViewTests: XCTestCase {

    private let style = MarkdownStyle.defaultStyle

    private func cell(_ text: String, link: URL? = nil) -> NSAttributedString {
        var attributes: [NSAttributedString.Key: Any] = [
            .font: style.bodyFont,
            .foregroundColor: style.textColor,
        ]
        if let link { attributes[.link] = link }
        return NSAttributedString(string: text, attributes: attributes)
    }

    private func makeModel(
        header: [String] = ["名称", "价格"],
        rows: [[String]] = [["苹果", "3.5"]]
    ) -> MarkdownTableModel {
        MarkdownTableModel(
            header: header.map { cell($0) },
            alignments: header.map { _ in NSTextAlignment.natural },
            rows: rows.map { $0.map { cell($0) } })
    }

    // MARK: - 布局算法

    func testNarrowTableStretchesToContainerWidth() {
        let layout = MarkdownTableView.computeLayout(
            model: makeModel(), style: style, containerWidth: 300)
        XCTAssertFalse(layout.scrollsHorizontally)
        XCTAssertEqual(layout.gridSize.width, 300, accuracy: 0.5)
        XCTAssertEqual(layout.columnWidths.count, 2)
        XCTAssertEqual(layout.rowHeights.count, 2) // 表头 + 1 数据行
    }

    func testWideTableScrollsHorizontally() {
        let longText = String(repeating: "很长的单元格内容", count: 20)
        let model = makeModel(
            header: [longText, longText],
            rows: [[longText, longText]])
        let layout = MarkdownTableView.computeLayout(
            model: model, style: style, containerWidth: 300)
        XCTAssertTrue(layout.scrollsHorizontally)
        XCTAssertGreaterThan(layout.gridSize.width, 300)
    }

    func testMultilineCellIncreasesRowHeight() {
        let single = MarkdownTableView.computeLayout(
            model: makeModel(), style: style, containerWidth: 300)
        let tall = MarkdownTableView.computeLayout(
            model: makeModel(rows: [["一行\n两行\n三行", "3.5"]]), style: style, containerWidth: 300)
        XCTAssertGreaterThan(tall.rowHeights[1], single.rowHeights[1])
        XCTAssertEqual(tall.gridSize.height, tall.rowHeights.reduce(0, +) + style.tableBorderWidth * 3, accuracy: 0.5)
    }

    // MARK: - 视图构建

    func testViewBuildsLabelsAndBorders() {
        let view = MarkdownTableView(model: makeModel(), style: style)
        // 2 列 2 行 → 4 个 label;边框 (2+1)+(2+1) = 6 条
        XCTAssertEqual(view.labelCountForTesting, 4)
        XCTAssertEqual(view.borderCountForTesting, 6)
    }

    func testHeaderLabelIsBold() {
        let view = MarkdownTableView(model: makeModel(), style: style)
        let headerText = view.headerLabelAttributedTextForTesting(at: 0)
        let font = headerText?.attributes(at: 0, effectiveRange: nil)[.font] as? UIFont
        XCTAssertNotNil(font)
        XCTAssertTrue(font!.fontDescriptor.symbolicTraits.contains(.traitBold))
    }

    func testPreferredHeightMatchesComputedLayout() {
        let model = makeModel()
        let view = MarkdownTableView(model: model, style: style)
        let layout = MarkdownTableView.computeLayout(model: model, style: style, containerWidth: 300)
        XCTAssertEqual(view.preferredHeight(forWidth: 300), layout.gridSize.height, accuracy: 0.5)
    }

    // MARK: - 链接点击

    func testLinkLabelTapExtractsURL() {
        let label = LinkLabel()
        label.frame = CGRect(x: 0, y: 0, width: 200, height: 24)
        label.attributedText = cell("点击这里", link: URL(string: "https://example.com"))
        label.layoutIfNeeded()
        var tapped: URL?
        label.onLinkTap = { tapped = $0 }
        label.tap(at: CGPoint(x: 20, y: 12))
        XCTAssertEqual(tapped, URL(string: "https://example.com"))
    }

    func testLinkLabelTapOutsideTextDoesNothing() {
        let label = LinkLabel()
        label.frame = CGRect(x: 0, y: 0, width: 200, height: 24)
        label.attributedText = cell("短", link: URL(string: "https://example.com"))
        label.layoutIfNeeded()
        var tapped: URL?
        label.onLinkTap = { tapped = $0 }
        label.tap(at: CGPoint(x: 190, y: 12))
        XCTAssertNil(tapped)
    }
}
#endif
```

- [ ] **Step 2: 运行测试确认失败**

Run: `xcodebuild test -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:CommonMarkUITests/MarkdownTableViewTests 2>&1 | grep -E "error:|failed" | head -5`
Expected: BUILD FAILED,error 类似 "cannot find 'MarkdownTableView' in scope"

- [ ] **Step 3: 实现 MarkdownTableView.swift**

```swift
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
        let adjusted = CGPoint(
            x: point.x - (bounds.width - usedRect.width) / 2 + usedRect.origin.x,
            y: point.y - (bounds.height - usedRect.height) / 2 + usedRect.origin.y)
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
    var onLinkTap: ((URL) -> Void)?
    /// 高度变化回调(EmbeddedViewSizing;表格高度随宽度确定,不异步变化,保留以遵守协议)。
    var onSizeChange: (() -> Void)?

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
            makeLabel(Self.boldedHeaderText(text, style: style), alignment: model.alignments[index])
        })
        for row in model.rows {
            labels.append(row.enumerated().map { index, text in
                makeLabel(text, alignment: index < model.alignments.count ? model.alignments[index] : .natural)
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
                        with: CGSize(width: .greatestFiniteMagnitude, height: .greatestFiniteMagnitude),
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
                        with: CGSize(width: max(widths[c] - insetH * 2, 1), height: .greatestFiniteMagnitude),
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
            for c in 0..<labels[r].count {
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
    func preferredHeight(forWidth width: CGFloat) -> CGFloat {
        let layout = Self.computeLayout(model: model, style: style, containerWidth: width)
        gridLayout = layout
        setNeedsLayout()
        return layout.gridSize.height
    }
}
#endif
```

- [ ] **Step 4: 运行测试确认通过**

Run: `xcodebuild test -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:CommonMarkUITests/MarkdownTableViewTests 2>&1 | grep -E "error:|Executed|failed" | tail -5`
Expected: "Executed 8 tests, 0 failures"

- [ ] **Step 5: Commit**

```bash
git add Sources/CommonMarkUI/MarkdownTableView.swift Tests/CommonMarkUITests/MarkdownTableViewTests.swift && git commit -m "feat(ui): add built-in table grid view with borders and link taps" -- Sources/CommonMarkUI/MarkdownTableView.swift Tests/CommonMarkUITests/MarkdownTableViewTests.swift
```

---

### Task 8: EmbeddedViewManager + MarkdownView 完整接线

**Files:**
- Create: `Sources/CommonMarkUI/EmbeddedViewManager.swift`
- Modify: `Sources/CommonMarkUI/MarkdownView.swift`
- Test: `Tests/CommonMarkUITests/MarkdownViewEmbeddedTests.swift`

- [ ] **Step 1: 编写失败的测试**

```swift
#if canImport(UIKit)
import XCTest
import UIKit
@testable import CommonMarkUI

final class MarkdownViewEmbeddedTests: XCTestCase {

    private func makeView(_ markdown: String, width: CGFloat = 320) -> MarkdownView {
        let view = MarkdownView(frame: CGRect(x: 0, y: 0, width: width, height: 600), textContainer: nil)
        view.markdown = markdown
        view.layoutIfNeeded()
        return view
    }

    private func firstImageView(in view: MarkdownView) -> MarkdownImageView? {
        view.subviews.compactMap { $0 as? MarkdownImageView }.first
    }

    func testTableAndImageCreateSubviews() {
        let view = makeView("| A |\n|---|\n| 1 |\n\n![alt](img.png)")
        XCTAssertEqual(view.subviews.compactMap { $0 as? MarkdownTableView }.count, 1)
        XCTAssertEqual(view.subviews.compactMap { $0 as? MarkdownImageView }.count, 1)
    }

    func testEmbeddedViewFrameMatchesAttachmentRect() {
        let view = makeView("前文段落。\n\n![alt](img.png)")
        let imageView = firstImageView(in: view)!
        XCTAssertFalse(imageView.frame.isEmpty)

        var attachmentRange = NSRange(location: NSNotFound, length: 0)
        view.textStorage.enumerateAttribute(
            .attachment, in: NSRange(location: 0, length: view.textStorage.length)
        ) { value, range, _ in
            if value is EmbeddedTextAttachment { attachmentRange = range }
        }
        XCTAssertNotEqual(attachmentRange.location, NSNotFound)
        let glyphRange = view.layoutManager.glyphRange(
            forCharacterRange: attachmentRange, actualCharacterRange: nil)
        var rect = view.layoutManager.boundingRect(forGlyphRange: glyphRange, in: view.textContainer)
        rect.origin.x += view.textContainerInset.left
        rect.origin.y += view.textContainerInset.top
        XCTAssertEqual(imageView.frame.origin.x, rect.origin.x, accuracy: 1)
        XCTAssertEqual(imageView.frame.origin.y, rect.origin.y, accuracy: 1)
        XCTAssertEqual(imageView.frame.width, rect.width, accuracy: 1)
    }

    func testImageHeightUpdatesAfterLoad() {
        let loader = StubImageLoader()
        loader.image = UIGraphicsImageRenderer(size: CGSize(width: 4, height: 2)).image { context in
            UIColor.red.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 4, height: 2))
        }
        let view = MarkdownView(frame: CGRect(x: 0, y: 0, width: 320, height: 600), textContainer: nil)
        view.imageLoader = loader
        view.markdown = "![alt](https://example.com/a.png)"
        view.layoutIfNeeded()
        let imageView = firstImageView(in: view)!
        XCTAssertEqual(imageView.frame.height, 120, accuracy: 1) // 占位高度
        imageView.load() // 同步桩 → loaded → onSizeChange → 高度回填
        XCTAssertEqual(imageView.frame.height, 147, accuracy: 1) // 294 / (4/2)
    }

    func testRerenderRemovesOldSubviews() {
        let view = makeView("![a](img.png)")
        XCTAssertNotNil(firstImageView(in: view))
        view.markdown = "纯文本"
        view.layoutIfNeeded()
        XCTAssertNil(firstImageView(in: view))
    }

    func testCustomViewProviderIsUsed() {
        let view = MarkdownView(frame: CGRect(x: 0, y: 0, width: 320, height: 600), textContainer: nil)
        let custom = UIView()
        view.imageViewProvider = { _ in custom }
        view.markdown = "![a](img.png)"
        XCTAssertTrue(custom.superview === view)
    }

    func testImageTapCallback() {
        let loader = StubImageLoader()
        loader.image = UIGraphicsImageRenderer(size: CGSize(width: 4, height: 2)).image { context in
            UIColor.red.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 4, height: 2))
        }
        let view = MarkdownView(frame: CGRect(x: 0, y: 0, width: 320, height: 600), textContainer: nil)
        view.imageLoader = loader
        var tapped: (url: URL?, alt: String)?
        view.onImageTap = { tapped = ($0, $1) }
        view.markdown = "![alt](img.png)"
        view.layoutIfNeeded()
        let imageView = firstImageView(in: view)!
        imageView.load()
        imageView.handleTap()
        XCTAssertEqual(tapped?.alt, "alt")
        XCTAssertEqual(tapped?.url, URL(string: "img.png"))
    }
}
#endif
```

(`StubImageLoader` 在 Task 6 的测试文件中已定义,同 target 内可直接使用。)

- [ ] **Step 2: 运行测试确认失败**

Run: `xcodebuild test -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:CommonMarkUITests/MarkdownViewEmbeddedTests 2>&1 | grep -E "error:|failed" | head -5`
Expected: BUILD FAILED,error 类似 "value of type 'MarkdownView' has no member 'imageLoader'"

- [ ] **Step 3: 实现 EmbeddedViewManager.swift**

```swift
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
```

**修改 MarkdownView.swift:**

1. `MarkdownViewLinkDelegate` 协议之后新增 OC 代理协议:

```swift
/// 嵌入视图工厂与图片点击的 Objective-C 代理(Swift 侧优先用 *Provider/onImageTap 闭包)。
@objc public protocol MarkdownViewEmbeddedDelegate: AnyObject {
    /// 返回自定义表格视图;返回 nil 使用内置 MarkdownTableView。
    @objc optional func markdownView(_ markdownView: MarkdownView, viewForTable model: MarkdownTableModel) -> UIView?
    /// 返回自定义图片视图;返回 nil 使用内置 MarkdownImageView。
    @objc optional func markdownView(_ markdownView: MarkdownView, viewForImage model: MarkdownImageModel) -> UIView?
    /// 图片点击。
    @objc optional func markdownView(_ markdownView: MarkdownView, didTapImageWithURL url: URL?, altText: String)
}
```

2. `MarkdownView` 类内新增成员(放在 `embeddedContents` 声明附近):

```swift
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

    private let embeddedViewManager = EmbeddedViewManager()
    private var lastRenderedWidth: CGFloat = 0
```

3. `renderMarkdown()` 与 `effectiveContentWidth()` 替换为:

```swift
    private func renderMarkdown() {
        let document = Self.parser.parse(markdown)
        lastRenderedWidth = effectiveContentWidth()
        let result = AttributedStringRenderer(style: style, contentWidth: lastRenderedWidth)
            .renderResult(document)
        attributedText = result.string
        embeddedContents = result.embeddedContents
        embeddedViewManager.install(contents: embeddedContents, in: self) { [weak self] content in
            guard let self else { return UIView() }
            return self.makeEmbeddedView(for: content)
        }
    }

    /// 文本可用宽度;视图尚未布局时回退 320。
    private func effectiveContentWidth() -> CGFloat {
        let width = EmbeddedViewManager.contentWidth(of: self)
        return width > 0 ? width : 320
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
```

4. 新增 `layoutSubviews` 重写(宽度变化时重渲染,使附件宽度/表格列宽跟随):

```swift
    public override func layoutSubviews() {
        super.layoutSubviews()
        let width = EmbeddedViewManager.contentWidth(of: self)
        if !markdown.isEmpty, width > 0, abs(width - lastRenderedWidth) > 0.5 {
            renderMarkdown() // 宽度变化:重建附件宽度与表格列宽;install 内已定位
            return
        }
        embeddedViewManager.layoutViews()
    }
```

- [ ] **Step 4: 运行测试确认通过**

Run: `xcodebuild test -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:CommonMarkUITests 2>&1 | grep -E "error:|Executed|failed" | tail -5`
Expected: 全部 CommonMarkUITests 通过(约 45 个用例),0 failures

- [ ] **Step 5: Commit**

```bash
git add Sources/CommonMarkUI/EmbeddedViewManager.swift Sources/CommonMarkUI/MarkdownView.swift Tests/CommonMarkUITests/MarkdownViewEmbeddedTests.swift && git commit -m "feat(ui): embed table/image views via attachment geometry manager" -- Sources/CommonMarkUI/EmbeddedViewManager.swift Sources/CommonMarkUI/MarkdownView.swift Tests/CommonMarkUITests/MarkdownViewEmbeddedTests.swift
```

---

### Task 9: Demo 更新 + 全量回归

**Files:**
- Modify: `Demo/MarkdownDemo/Sources/Examples.swift`
- Modify: `Demo/MarkdownDemo/Sources/ExampleDetailViewController.swift`

> Demo 当前经 CocoaPods 集成(`import CommonMark` 单一模块),构建走 `MarkdownDemo.xcworkspace`;新增源码文件需先 `pod install` 让 Pods 工程收编。

- [ ] **Step 1: 更新 Examples.swift(两处独立替换;Swift 多行字符串内容行缩进不得小于收尾 `"""` 的 8 空格)**

替换 1——把原 `("表格", ...)` 一项替换为以下两项(表格含行内样式;图片含属性尺寸/自适应/失败重试三种形态):

```swift
        ("表格", """
        | 名称 | 价格 | 备注 |
        |:-----|-----:|:-----|
        | 苹果 | 3.5 | **特价** |
        | 香蕉 | 2.0 | `进口` |
        | 樱桃 | 12.0 | [详情](https://example.com) |
        """),
        ("图片", """
        带尺寸属性的图片:

        ![指定尺寸](https://picsum.photos/400/200){width=200 height=100}

        自适应宽度图片:

        ![自适应](https://picsum.photos/600/300)

        加载失败的图片(可点击重试):

        ![本地不存在](missing.png)
        """),
```

替换 2——把原 `("链接与图片", ...)` 一项替换为(图片已单列,此处只留链接):

```swift
        ("链接", """
        [CommonMark 官网](https://commonmark.org) 与自动链接 www.example.com。
        """),
```

- [ ] **Step 2: 更新 ExampleDetailViewController.swift**

在 `markdownView.markdown = markdownText` 之前插入 onImageTap 演示:

```swift
        markdownView.onImageTap = { [weak self] url, alt in
            let alert = UIAlertController(
                title: "点击图片",
                message: "\(alt)\n\(url?.absoluteString ?? "无 URL")",
                preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "好", style: .default))
            self?.present(alert, animated: true)
        }
```

- [ ] **Step 3: 构建 Demo(pod install 收编新文件后走 workspace)**

Run: `cd Demo/MarkdownDemo && pod install 2>&1 | tail -2 && xcodebuild -workspace MarkdownDemo.xcworkspace -scheme MarkdownDemo -destination 'platform=iOS Simulator,name=iPhone 17' build 2>&1 | grep -E "error:|BUILD" | tail -3`
Expected: BUILD SUCCEEDED

- [ ] **Step 4: 全量回归(iOS 模拟器全部测试)**

Run: `xcodebuild test -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17' 2>&1 | grep -E "error:|TEST FAILED|TEST SUCCEEDED|Executed.*tests" | tail -15`
Expected: TEST SUCCEEDED,0 failures

- [ ] **Step 5: macOS SPM 回归(CommonMarkUI 条件编译为空,不受影响)**

Run: `swift build 2>&1 | tail -1 && swift test 2>&1 | grep -E "error:|failed \(" | head -5; echo "exit: $?"`
Expected: Build complete;无 failed

- [ ] **Step 6: Commit**

```bash
git add Demo/MarkdownDemo/Sources/Examples.swift Demo/MarkdownDemo/Sources/ExampleDetailViewController.swift && git commit -m "demo: showcase embedded table/image views and image tap callback" -- Demo/MarkdownDemo/Sources/Examples.swift Demo/MarkdownDemo/Sources/ExampleDetailViewController.swift
```

---

## 已知执行偏差(相对设计文档)

1. `MarkdownImageLoader.loadImage(for:completion:)` 的 completion 未加 `@MainActor` 标注:`@objc` 协议方法无法用 actor 隔离的闭包类型(OC 不可表示),改为文档注释承诺"completion 保证在主线程回调"。
2. Demo 构建验证走 `MarkdownDemo.xcworkspace`(CocoaPods)而非 xcodeproj——本分支正在进行 CocoaPods 集成,Demo 的 pbxproj 已改为引用 Pods。

## 执行期偏差记录(2026-08-16 执行完成)

1. **模型 @objc 可表示性**:`MarkdownImageModel.width/height` 由 `CGFloat?` 改为 `NSNumber?`(可选值类型在 @objc 中不可表示);`MarkdownTableModel.alignments` 由 `[NSTextAlignment]` 改为 `[NSNumber]`,另增 Swift 便利构造 `init(header:alignmentValues:rows:)` 与计算属性 `alignmentValues`。
2. **EmbeddedTextAttachment 初始化链**:NSTextAttachment 的 NSCoding 链路会经 self 动态分发到指定初始化器 `init(data:ofType:)`,子类必须显式重写(否则命中编译器陷阱);且该动态分发会触发 Swift 存储属性的重复默认初始化,故 `init(coder:)` 在 `super.init` 之后再解码赋值(`_contentID` 用可选存储)。
3. **Task 4 测试改为 MarkdownView 驱动**:测试 bundle 只链接 CommonMarkUI/CommonMark,不能 import CommonMarkExtGFMTables 构造 AST;`testEmptyHeaderCellsStillEmbed` 替代"空表头"用例(解析器不会产出无行表头)。
4. **`testImageInvalidDestinationHasNilURL` 改用手工构造 AST**:解析器不产出含空白的 destination,且现代 Foundation 的 `URL(string:)` 会自动百分号编码(`linkURL` 的空白守卫是唯一 nil 路径)。
5. **LinkLabel 命中测试**:UILabel 垂直居中、水平按 textAlignment 分布——按对齐方式换算文本原点(原计划统一按水平居中换算,左对齐文本会算错)。
6. **超宽滚动测试数据**:CJK 文本经 `.byWords` 逐字分词可被压缩,改用不可拆分的 100 字符长单词触发横向滚动分支。
7. **EmbeddedViewSizing 协议要求的成员标记 `public`**(公开协议的遵循要求)。
8. **Demo commit(73efaa1)包含 ExampleDetailViewController.swift 中一处预先存在的未暂存改动**(`import CommonMarkUI` → `import CommonMark`,CocoaPods 迁移 WIP);该改动是 Demo 在 pods 下编译的必要条件,随 demo 提交一并入库。
