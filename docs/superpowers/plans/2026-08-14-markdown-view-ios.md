# MarkdownView(iOS UIKit 组件)+ Demo 实现计划

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 按 `docs/superpowers/specs/2026-08-14-markdown-view-ios-design.md` 实现库内 `MarkdownView`(UIKit 组件,新 SPM target `CommonMarkUI`)及 iOS demo app。

**Architecture:** `AttributedStringRenderer`(AbstractVisitor 子类,样式栈)把 CommonMark AST 渲染为 `NSAttributedString`;`MarkdownView: UITextView` 持有全扩展 Parser,设置 `markdown`/`style` 时同步渲染。整个 target 用 `#if canImport(UIKit)` 包裹,macOS 下编译为空。Demo 为独立手写 Xcode 工程,以本地包方式引用仓库根。

**Tech Stack:** Swift 5.9 / SPM、UIKit(TextKit)、XCTest、Xcode 26.5(iPhone 17 模拟器可用)。

## 仓库关键事实(执行时不要重新探索,直接用)

- Visitor:`Sources/CommonMark/Node/AbstractVisitor.swift`,`open class AbstractVisitor: Visitor`,`open func visit(_ xxx: Xxx)` 覆盖 + `visitChildren(node)` 下降。扩展节点(Alert/TableCell/Strikethrough 等)是 `CustomNode`/`CustomBlock` 子类,经 `visit(_ customNode: CustomNode)` / `visit(_ customBlock: CustomBlock)` 分发。
- 核心节点属性:`Heading.level: Int`、`Text.literal: String?`、`Code.literal`、`FencedCodeBlock.literal/info`、`IndentedCodeBlock.literal`、`Link.destination/title: String?`、`Image.destination/title`、`HtmlInline.literal`、`HtmlBlock.literal`、`OrderedList.markerStartNumber: Int?`、`ThematicBreak` 无属性。`Node.firstChild/.next` 遍历。
- 扩展节点:`Alert.type: String`(全大写,如 "NOTE")、`AlertTitle`、`FootnoteReference.label`、`FootnoteDefinition.label`、`InlineFootnote`、`TaskListItemMarker.checked: Bool`、`ImageAttributes`、`TableBlock/TableHead/TableBody/TableRow`、`TableCell.header: Bool` + `TableCell.alignment: TableCell.Alignment?`(.left/.center/.right)、`Strikethrough`、`Ins`、`YamlFrontMatterBlock`。
- **TaskListItems AST 结构(已核实)**:`TaskListItemMarker` 是 `ListItem` 的**第一个子节点**(Paragraph 之前,不是 Paragraph 的子节点),后续 Text 已被 trim(无前导空格)。marker 渲染 `"☑ "`(带尾随空格)即可得到 `"☑ done"`。
- 扩展 `create()`:`StrikethroughExtension/InsExtension/HeadingAnchorExtension/TaskListItemsExtension/ImageAttributesExtension/AutolinkExtension/YamlFrontMatterExtension/TablesExtension/AlertsExtension/FootnotesExtension` 均有 `public static func create() -> any Extension`。`AlertsExtension.standardTypes: [String: String]` = NOTE/TIP/IMPORTANT/WARNING/CAUTION → 标题。
- Parser:`Parser.builder().extensions([any Extension]).build()` → `parser.parse(String) -> Node`。`HeadingAnchorExtension` 仅是 HtmlRendererExtension,放进 extensions 列表对解析无副作用。
- 工程生成:`etc/generate-xcodeproj.py` 只产 `project.pbxproj`(确定性 UUID = md5("commonmark-swift:"+key)[:24])。scheme `CommonMark.xcodeproj/xcshareddata/xcschemes/CommonMark-All.xcscheme` 手工维护,注册全部 test bundle。`CommonMarkUITests` 的 target UUID( scheme 用)= `420374BCA5D9787BA8CAADF5`。
- 测试运行(macOS 上 UIKit 代码编译为空,必须跑 iOS 模拟器):
  `xcodebuild test -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:CommonMarkUITests 2>&1 | grep -E "error:|Executed|failed" | tail -10`
- 提交约定:`git -c user.name="opencode" -c user.email="opencode@local" commit -m "..."`,conventional commits 英文。
- 仓库无 AGENTS.md/README.md,无需同步文档。

---

### Task 1: 提交多平台 Xcode 工程准备改动(工作区已有)

工作区已有未提交改动:`etc/generate-xcodeproj.py`(SDKROOT=auto、SUPPORTED_PLATFORMS、IPHONEOS_DEPLOYMENT_TARGET=16、XCTest 链接方式改造)与重新生成的 `CommonMark.xcodeproj/project.pbxproj`。这是上个 session 为 iOS 支持做的准备,验证后提交。

**Files:**
- Modify(已改,仅验证+提交): `etc/generate-xcodeproj.py`、`CommonMark.xcodeproj/project.pbxproj`

- [ ] **Step 1: 确认生成器幂等**

Run: `python3 etc/generate-xcodeproj.py && git diff --stat CommonMark.xcodeproj/project.pbxproj`
Expected: diff 与当前工作区一致(重新生成不产生新差异)。

- [ ] **Step 2: macOS 构建验证**

Run: `xcodebuild -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=macOS' build 2>&1 | tail -3`
Expected: `BUILD SUCCEEDED`

- [ ] **Step 3: iOS 模拟器构建验证**

Run: `xcodebuild -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17' build 2>&1 | tail -3`
Expected: `BUILD SUCCEEDED`

- [ ] **Step 4: Commit**

```bash
git add etc/generate-xcodeproj.py CommonMark.xcodeproj/project.pbxproj CommonMark.xcodeproj/xcuserdata/meetyou.xcuserdatad/xcschemes/xcschememanagement.plist
git -c user.name="opencode" -c user.email="opencode@local" commit -m "build: make library Xcode project multi-platform (macOS 13+/iOS 16+)"
```

---

### Task 2: Package.swift 增加 CommonMarkUI + 编译骨架

**Files:**
- Modify: `Package.swift`
- Create: `Sources/CommonMarkUI/MarkdownStyle.swift`、`Sources/CommonMarkUI/MarkdownView.swift`、`Sources/CommonMarkUI/AttributedStringRenderer.swift`
- Create: `Tests/CommonMarkUITests/MarkdownStyleTests.swift`

- [ ] **Step 1: Package.swift — products 数组追加(在 Footnotes 一行后)**

```swift
        .library(name: "CommonMarkExtFootnotes", targets: ["CommonMarkExtFootnotes"]),
        .library(name: "CommonMarkUI", targets: ["CommonMarkUI"]),
```

- [ ] **Step 2: Package.swift — targets 数组追加(在 CommonMarkExtFootnotes target 后)**

```swift
        .target(
            name: "CommonMarkUI",
            dependencies: [
                "CommonMark", "CommonMarkExtGFMStrikethrough", "CommonMarkExtIns",
                "CommonMarkExtHeadingAnchor", "CommonMarkExtTaskListItems",
                "CommonMarkExtImageAttributes", "CommonMarkExtAutolink",
                "CommonMarkExtYAMLFrontMatter", "CommonMarkExtGFMTables",
                "CommonMarkExtGFMAlerts", "CommonMarkExtFootnotes",
            ]
        ),
        .testTarget(
            name: "CommonMarkUITests",
            dependencies: ["CommonMarkUI", "CommonMark"]
        ),
```

- [ ] **Step 3: 骨架文件(4 个,内容同为条件编译 guard;后续任务填充)**

`Sources/CommonMarkUI/MarkdownStyle.swift`、`Sources/CommonMarkUI/MarkdownView.swift`、`Sources/CommonMarkUI/AttributedStringRenderer.swift`、`Tests/CommonMarkUITests/MarkdownStyleTests.swift` 均写为:

```swift
#if canImport(UIKit)
#endif
```

- [ ] **Step 4: macOS 构建验证(SPM 全平台可构建)**

Run: `swift build 2>&1 | tail -2`
Expected: `Build complete!`

- [ ] **Step 5: Commit**

```bash
git add Package.swift Sources/CommonMarkUI Tests/CommonMarkUITests
git -c user.name="opencode" -c user.email="opencode@local" commit -m "feat(ui): add CommonMarkUI target skeleton (iOS-only, empty on macOS)"
```

---

### Task 3: generate-xcodeproj.py 注册新 target + scheme 注册 + iOS 构建验证

**Files:**
- Modify: `etc/generate-xcodeproj.py`(TARGETS 列表)
- Modify: `CommonMark.xcodeproj/xcshareddata/xcschemes/CommonMark-All.xcscheme`(Testables)
- Regenerate: `CommonMark.xcodeproj/project.pbxproj`

- [ ] **Step 1: TARGETS 追加两行(framework 行放 YAMLFrontMatter 后,test 行放最后)**

```python
    ("CommonMarkExtYAMLFrontMatter", "Sources/CommonMarkExtYAMLFrontMatter", "framework", ["CommonMark"]),
    ("CommonMarkUI", "Sources/CommonMarkUI", "framework", ["CommonMark", "CommonMarkExtAutolink", "CommonMarkExtFootnotes", "CommonMarkExtGFMAlerts", "CommonMarkExtGFMStrikethrough", "CommonMarkExtGFMTables", "CommonMarkExtHeadingAnchor", "CommonMarkExtImageAttributes", "CommonMarkExtIns", "CommonMarkExtTaskListItems", "CommonMarkExtYAMLFrontMatter"]),
```

test 区最后一行后追加:

```python
    ("CommonMarkExtYAMLFrontMatterTests", "Tests/CommonMarkExtYAMLFrontMatterTests", "test", ["CommonMarkExtYAMLFrontMatter", "CommonMark", "CommonMarkTestUtil"]),
    ("CommonMarkUITests", "Tests/CommonMarkUITests", "test", ["CommonMarkUI", "CommonMark"]),
```

- [ ] **Step 2: 重新生成工程**

Run: `python3 etc/generate-xcodeproj.py`
Expected: 无输出(pbxproj 重写),`git diff --stat CommonMark.xcodeproj/project.pbxproj` 显示变更。

- [ ] **Step 3: scheme 注册 CommonMarkUITests**

在 `CommonMark-All.xcscheme` 的 `</Testables>` 之前插入(BlueprintIdentifier 为确定性 UUID,与生成器一致):

```xml
         <TestableReference
            skipped = "NO"
            parallelizable = "NO">
            <BuildableReference
               BuildableIdentifier = "primary"
               BlueprintIdentifier = "420374BCA5D9787BA8CAADF5"
               BuildableName = "CommonMarkUITests.xctest"
               BlueprintName = "CommonMarkUITests"
               ReferencedContainer = "container:CommonMark.xcodeproj">
            </BuildableReference>
         </TestableReference>
```

- [ ] **Step 4: iOS 模拟器构建验证(此时测试 target 为空,grep 到 BUILD SUCCEEDED 即可)**

Run: `xcodebuild -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17' build 2>&1 | tail -3`
Expected: `BUILD SUCCEEDED`

- [ ] **Step 5: Commit**

```bash
git add etc/generate-xcodeproj.py CommonMark.xcodeproj
git -c user.name="opencode" -c user.email="opencode@local" commit -m "build: register CommonMarkUI/CommonMarkUITests in library Xcode project"
```

---

### Task 4: MarkdownStyle(TDD)

**Files:**
- Modify: `Sources/CommonMarkUI/MarkdownStyle.swift`
- Test: `Tests/CommonMarkUITests/MarkdownStyleTests.swift`

- [ ] **Step 1: 写失败测试** — `Tests/CommonMarkUITests/MarkdownStyleTests.swift` 全量替换:

```swift
#if canImport(UIKit)
import XCTest
import UIKit
import CommonMarkUI

final class MarkdownStyleTests: XCTestCase {

    func testDefaultStyleValues() {
        let style = MarkdownStyle.defaultStyle
        XCTAssertEqual(style.headingFonts.count, 6)
        XCTAssertEqual(style.textColor, .label)
        XCTAssertEqual(style.secondaryTextColor, .secondaryLabel)
        XCTAssertEqual(style.linkColor, .systemBlue)
        XCTAssertEqual(style.codeBackgroundColor, .secondarySystemBackground)
        XCTAssertEqual(style.quoteBarColor, .systemGray)
        XCTAssertEqual(style.quoteIndent, 12)
        XCTAssertEqual(style.paragraphSpacing, 8)
        XCTAssertEqual(style.lineSpacing, 2)
        XCTAssertNil(style.checkboxCheckedImage)
        XCTAssertNil(style.checkboxUncheckedImage)
        XCTAssertGreaterThan(style.headingFonts[0].pointSize, style.bodyFont.pointSize)
    }
}
#endif
```

- [ ] **Step 2: 跑测试确认失败(编译错误即失败)**

Run: `xcodebuild test -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:CommonMarkUITests 2>&1 | grep -E "error:|failed" | head -5`
Expected: `error: cannot find 'MarkdownStyle' in scope`

- [ ] **Step 3: 实现** — `Sources/CommonMarkUI/MarkdownStyle.swift` 全量替换:

```swift
#if canImport(UIKit)
import UIKit

/// MarkdownView 的渲染样式。成员均为 UIKit 值类型,Objective-C 可直接读写。
@objc public final class MarkdownStyle: NSObject {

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
    /// 表格边框色(预留;文本表渲染不使用)。
    @objc public var tableBorderColor: UIColor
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
        codeFont = .monospacedSystemFont(ofSize: body.pointSize * 0.9, weight: .regular)
        codeBackgroundColor = .secondarySystemBackground
        codeBlockCornerRadius = 6
        quoteBarColor = .systemGray
        quoteIndent = 12
        paragraphSpacing = 8
        lineSpacing = 2
        tableBorderColor = .separator
        checkboxCheckedImage = nil
        checkboxUncheckedImage = nil
        super.init()
    }
}
#endif
```

- [ ] **Step 4: 跑测试确认通过**

Run: `xcodebuild test -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:CommonMarkUITests 2>&1 | grep -E "error:|Executed|failed" | tail -5`
Expected: `Executed 1 test, with 0 failures`

- [ ] **Step 5: Commit**

```bash
git add Sources/CommonMarkUI/MarkdownStyle.swift Tests/CommonMarkUITests/MarkdownStyleTests.swift
git -c user.name="opencode" -c user.email="opencode@local" commit -m "feat(ui): add MarkdownStyle with default value ladder"
```

---

### Task 5: MarkdownView + AttributedStringRenderer 核心(TDD)

核心块级/行内:document/paragraph/text/heading/strong/emphasis/inline code/fenced+indented code block/soft+hard line break/thematic break + 段落间距。MarkdownView 本任务不含链接回调(Task 7 加)。

**Files:**
- Modify: `Sources/CommonMarkUI/MarkdownView.swift`
- Modify: `Sources/CommonMarkUI/AttributedStringRenderer.swift`
- Test: `Tests/CommonMarkUITests/MarkdownViewCoreTests.swift`

- [ ] **Step 1: 写失败测试** — 新建 `Tests/CommonMarkUITests/MarkdownViewCoreTests.swift`:

```swift
#if canImport(UIKit)
import XCTest
import UIKit
import CommonMark
import CommonMarkUI

final class MarkdownViewCoreTests: XCTestCase {

    private func render(_ markdown: String, style: MarkdownStyle = .defaultStyle) -> NSAttributedString {
        let view = MarkdownView(frame: .zero, textContainer: nil)
        view.style = style
        view.markdown = markdown
        return view.attributedText
    }

    private func attributes(of substring: String, in string: NSAttributedString) -> [NSAttributedString.Key: Any]? {
        let range = (string.string as NSString).range(of: substring)
        guard range.location != NSNotFound else { return nil }
        return string.attributes(at: range.location, effectiveRange: nil)
    }

    func testHeadingUsesHeadingFontLadder() {
        let style = MarkdownStyle.defaultStyle
        let result = render("# Title\n\nbody", style: style)
        let titleFont = attributes(of: "Title", in: result)?[.font] as? UIFont
        let bodyFont = attributes(of: "body", in: result)?[.font] as? UIFont
        XCTAssertEqual(titleFont?.pointSize, style.headingFonts[0].pointSize)
        XCTAssertEqual(bodyFont?.pointSize, style.bodyFont.pointSize)
        XCTAssertGreaterThan(titleFont!.pointSize, bodyFont!.pointSize)
    }

    func testStrongEmphasisAndNestedTraits() {
        let result = render("**bold** *italic* ***both***")
        let boldFont = attributes(of: "bold", in: result)?[.font] as? UIFont
        XCTAssertTrue(boldFont!.fontDescriptor.symbolicTraits.contains(.traitBold))
        let italicFont = attributes(of: "italic", in: result)?[.font] as? UIFont
        XCTAssertTrue(italicFont!.fontDescriptor.symbolicTraits.contains(.traitItalic))
        let bothFont = attributes(of: "both", in: result)?[.font] as? UIFont
        XCTAssertTrue(bothFont!.fontDescriptor.symbolicTraits.contains(.traitBold))
        XCTAssertTrue(bothFont!.fontDescriptor.symbolicTraits.contains(.traitItalic))
    }

    func testInlineCodeUsesCodeFontAndBackground() {
        let style = MarkdownStyle.defaultStyle
        let result = render("a `code` b", style: style)
        let attrs = attributes(of: "code", in: result)
        XCTAssertEqual((attrs?[.font] as? UIFont)?.fontName, style.codeFont.fontName)
        XCTAssertEqual(attrs?[.backgroundColor] as? UIColor, style.codeBackgroundColor)
    }

    func testParagraphSpacingAttribute() {
        let style = MarkdownStyle.defaultStyle
        let result = render("first\n\nsecond", style: style)
        let paragraphStyle = attributes(of: "first", in: result)?[.paragraphStyle] as? NSParagraphStyle
        XCTAssertEqual(paragraphStyle?.paragraphSpacing, style.paragraphSpacing)
    }

    func testSoftAndHardLineBreak() {
        let result = render("a\nb  \nc")
        XCTAssertTrue(result.string.contains("a\nb\nc"))
    }

    func testThematicBreakRendersDividerLine() {
        let result = render("a\n\n---\n\nb")
        XCTAssertTrue(result.string.contains("────"))
    }

    func testFencedCodeBlockUsesCodeFontAndNoTrailingNewline() {
        let style = MarkdownStyle.defaultStyle
        let result = render("```\nlet x = 1\n```", style: style)
        let font = attributes(of: "let x = 1", in: result)?[.font] as? UIFont
        XCTAssertEqual(font?.fontName, style.codeFont.fontName)
        XCTAssertFalse(result.string.hasSuffix("\n"))
    }
}
#endif
```

- [ ] **Step 2: 跑测试确认失败**

Run: `xcodebuild test -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:CommonMarkUITests 2>&1 | grep -E "error:|failed" | head -5`
Expected: `error: cannot find 'MarkdownView' in scope`

- [ ] **Step 3: 实现 MarkdownView** — `Sources/CommonMarkUI/MarkdownView.swift` 全量替换:

```swift
#if canImport(UIKit)
import UIKit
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
        didSet { renderMarkdown() }
    }

    /// 渲染样式;设置时对当前 markdown 重新渲染。
    @objc public var style: MarkdownStyle = .defaultStyle {
        didSet {
            applyStyle()
            renderMarkdown()
        }
    }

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
        applyStyle()
    }

    private func applyStyle() {
        textContainerInset = UIEdgeInsets(top: 8, left: 8, bottom: 8, right: 8)
        linkTextAttributes = [.foregroundColor: style.linkColor]
    }

    private func renderMarkdown() {
        let document = Self.parser.parse(markdown)
        attributedText = AttributedStringRenderer(style: style).render(document)
    }
}
#endif
```

- [ ] **Step 4: 实现渲染器核心** — `Sources/CommonMarkUI/AttributedStringRenderer.swift` 全量替换:

```swift
#if canImport(UIKit)
import UIKit
import CommonMark

/// AST → NSAttributedString 渲染器(内部)。样式栈:进入行内节点 push 属性,离开 pop,
/// 嵌套(粗体内斜体)经 UIFontDescriptor symbolicTraits 叠加。
final class AttributedStringRenderer: AbstractVisitor {

    private let style: MarkdownStyle
    private let output = NSMutableAttributedString()
    private var attributeStack: [[NSAttributedString.Key: Any]] = []
    private var currentAttributes: [NSAttributedString.Key: Any]
    private var listStack: [ListContext] = []
    private var quoteDepth = 0

    private struct ListContext {
        let ordered: Bool
        var nextIndex: Int
    }

    init(style: MarkdownStyle) {
        self.style = style
        self.currentAttributes = [
            .font: style.bodyFont,
            .foregroundColor: style.textColor,
        ]
        super.init()
    }

    func render(_ node: Node) -> NSAttributedString {
        node.accept(self)
        trimTrailingNewlines()
        return output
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

    /// 为 [start, 当前末尾) 范围应用段落样式并补一个换行。
    private func endBlock(start: Int) {
        if output.length > start {
            output.addAttribute(
                .paragraphStyle, value: makeParagraphStyle(indent: blockIndent),
                range: NSRange(location: start, length: output.length - start))
        }
        append("\n")
    }

    private func trimTrailingNewlines() {
        while output.length > 0, output.string.hasSuffix("\n") {
            output.deleteCharacters(in: NSRange(location: output.length - 1, length: 1))
        }
    }

    // MARK: - 块级节点

    override func visit(_ paragraph: Paragraph) {
        let start = output.length
        if quoteDepth > 0 {
            append(String(repeating: "▍ ", count: quoteDepth), overrides: [.foregroundColor: style.quoteBarColor])
        }
        visitChildren(paragraph)
        endBlock(start: start)
    }

    override func visit(_ heading: Heading) {
        let start = output.length
        let font = style.headingFonts[max(0, min(5, heading.level - 1))]
        pushAttributes([.font: font])
        visitChildren(heading)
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
        let start = output.length
        var text = literal
        while text.hasSuffix("\n") { text.removeLast() }
        pushAttributes([.font: style.codeFont, .backgroundColor: style.codeBackgroundColor])
        append(text)
        popAttributes()
        endBlock(start: start)
    }

    override func visit(_ thematicBreak: ThematicBreak) {
        let start = output.length
        append(String(repeating: "─", count: 24), overrides: [.foregroundColor: style.secondaryTextColor])
        endBlock(start: start)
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

    override func visit(_ softLineBreak: SoftLineBreak) {
        append("\n")
    }

    override func visit(_ hardLineBreak: HardLineBreak) {
        append("\n")
    }
}
#endif
```

(此时 `listStack`/`quoteDepth`/`blockIndent` 中列表与引用部分尚未使用,Task 6 会用;保留以免后续任务改签名。)

- [ ] **Step 5: 跑测试确认通过**

Run: `xcodebuild test -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:CommonMarkUITests 2>&1 | grep -E "error:|Executed|failed" | tail -5`
Expected: `Executed 8 test`(7 个 core + 1 个 style),`with 0 failures`

- [ ] **Step 6: Commit**

```bash
git add Sources/CommonMarkUI Tests/CommonMarkUITests
git -c user.name="opencode" -c user.email="opencode@local" commit -m "feat(ui): add MarkdownView and core attributed-string rendering"
```

---

### Task 6: 列表 + 任务清单 + 引用块(TDD)

**Files:**
- Modify: `Sources/CommonMarkUI/AttributedStringRenderer.swift`(追加方法)
- Test: `Tests/CommonMarkUITests/MarkdownViewListQuoteTests.swift`

- [ ] **Step 1: 写失败测试** — 新建 `Tests/CommonMarkUITests/MarkdownViewListQuoteTests.swift`:

```swift
#if canImport(UIKit)
import XCTest
import UIKit
import CommonMarkUI

final class MarkdownViewListQuoteTests: XCTestCase {

    private func render(_ markdown: String, style: MarkdownStyle = .defaultStyle) -> NSAttributedString {
        let view = MarkdownView(frame: .zero, textContainer: nil)
        view.style = style
        view.markdown = markdown
        return view.attributedText
    }

    private func attributes(of substring: String, in string: NSAttributedString) -> [NSAttributedString.Key: Any]? {
        let range = (string.string as NSString).range(of: substring)
        guard range.location != NSNotFound else { return nil }
        return string.attributes(at: range.location, effectiveRange: nil)
    }

    func testUnorderedListMarkerAndIndent() {
        let result = render("- apple\n- banana")
        XCTAssertTrue(result.string.contains("• apple"))
        XCTAssertTrue(result.string.contains("• banana"))
        let ps = attributes(of: "apple", in: result)?[.paragraphStyle] as? NSParagraphStyle
        XCTAssertGreaterThan(ps?.headIndent ?? 0, 0)
    }

    func testOrderedListNumbersIncrement() {
        let result = render("1. one\n2. two")
        XCTAssertTrue(result.string.contains("1. one"))
        XCTAssertTrue(result.string.contains("2. two"))
    }

    func testOrderedListHonorsStartNumber() {
        let result = render("3. three\n4. four")
        XCTAssertTrue(result.string.contains("3. three"))
        XCTAssertTrue(result.string.contains("4. four"))
    }

    func testNestedListIncreasesIndent() {
        let result = render("- a\n  - b")
        let outer = attributes(of: "a", in: result)?[.paragraphStyle] as? NSParagraphStyle
        let inner = attributes(of: "b", in: result)?[.paragraphStyle] as? NSParagraphStyle
        XCTAssertGreaterThan(inner!.headIndent, outer!.headIndent)
    }

    func testTaskListCheckboxes() {
        let result = render("- [x] done\n- [ ] todo")
        XCTAssertTrue(result.string.contains("☑ done"))
        XCTAssertTrue(result.string.contains("☐ todo"))
    }

    func testBlockQuoteBarAndIndent() {
        let style = MarkdownStyle.defaultStyle
        let result = render("> quote", style: style)
        XCTAssertTrue(result.string.contains("▍"))
        let barAttrs = attributes(of: "▍", in: result)
        XCTAssertEqual(barAttrs?[.foregroundColor] as? UIColor, style.quoteBarColor)
        let ps = attributes(of: "quote", in: result)?[.paragraphStyle] as? NSParagraphStyle
        XCTAssertGreaterThan(ps?.headIndent ?? 0, 0)
    }
}
#endif
```

- [ ] **Step 2: 跑测试确认失败**

Run: `xcodebuild test -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:CommonMarkUITests/MarkdownViewListQuoteTests 2>&1 | grep -E "error:|Executed|failed" | tail -5`
Expected: 6 个测试失败(断言失败,如无 "• apple")。

- [ ] **Step 3: 渲染器追加实现** — 在 `AttributedStringRenderer.swift` 的 `// MARK: - 行内节点` 之前插入:

```swift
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
        append(marker, overrides: [.foregroundColor: style.secondaryTextColor])
        visitChildren(listItem)
    }

    override func visit(_ blockQuote: BlockQuote) {
        quoteDepth += 1
        visitChildren(blockQuote)
        quoteDepth -= 1
    }

    // MARK: - 自定义节点分发(扩展)

    override func visit(_ customNode: CustomNode) {
        if let marker = customNode as? TaskListItemMarker {
            renderTaskListMarker(marker)
        } else {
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
```

同时在文件顶部 `import CommonMark` 之后追加:

```swift
import CommonMarkExtTaskListItems
```

- [ ] **Step 4: 跑测试确认通过**

Run: `xcodebuild test -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:CommonMarkUITests 2>&1 | grep -E "error:|Executed|failed" | tail -5`
Expected: `Executed 14 tests, with 0 failures`

- [ ] **Step 5: Commit**

```bash
git add Sources/CommonMarkUI Tests/CommonMarkUITests
git -c user.name="opencode" -c user.email="opencode@local" commit -m "feat(ui): render lists, task list checkboxes and block quotes"
```

---

### Task 7: 链接 / Autolink / 图片 / HTML + 链接点击回调(TDD)

**Files:**
- Modify: `Sources/CommonMarkUI/AttributedStringRenderer.swift`(追加 visit(link/image/htmlInline/htmlBlock))
- Modify: `Sources/CommonMarkUI/MarkdownView.swift`(加 onLinkTap/linkDelegate/UITextViewDelegate)
- Test: `Tests/CommonMarkUITests/MarkdownViewLinkImageTests.swift`

- [ ] **Step 1: 写失败测试** — 新建 `Tests/CommonMarkUITests/MarkdownViewLinkImageTests.swift`:

```swift
#if canImport(UIKit)
import XCTest
import UIKit
import CommonMark
@testable import CommonMarkUI

final class MarkdownViewLinkImageTests: XCTestCase {

    private func render(_ markdown: String, style: MarkdownStyle = .defaultStyle) -> NSAttributedString {
        let view = MarkdownView(frame: .zero, textContainer: nil)
        view.style = style
        view.markdown = markdown
        return view.attributedText
    }

    private func attributes(of substring: String, in string: NSAttributedString) -> [NSAttributedString.Key: Any]? {
        let range = (string.string as NSString).range(of: substring)
        guard range.location != NSNotFound else { return nil }
        return string.attributes(at: range.location, effectiveRange: nil)
    }

    func testLinkAttributeValue() {
        let result = render("[commonmark](https://commonmark.org)")
        let url = attributes(of: "commonmark", in: result)?[.link] as? URL
        XCTAssertEqual(url, URL(string: "https://commonmark.org"))
    }

    func testInvalidLinkDestinationHasNoLinkAttribute() {
        // 手工构造 AST:destination 含空格,URL(string:) 返回 nil → 不加 .link
        let document = Document()
        let paragraph = Paragraph()
        let link = Link("ht tp", nil)
        link.appendChild(Text("label"))
        paragraph.appendChild(link)
        document.appendChild(paragraph)
        let rendered = AttributedStringRenderer(style: .defaultStyle).render(document)
        XCTAssertNil(attributes(of: "label", in: rendered)?[.link])
    }

    func testAutolinkExtensionProducesLink() {
        let result = render("visit www.example.com now")
        let url = attributes(of: "www.example.com", in: result)?[.link] as? URL
        XCTAssertEqual(url, URL(string: "http://www.example.com"))
    }

    func testImageRendersAttachmentAndAltText() {
        let result = render("![alt text](img.png)")
        XCTAssertTrue(result.string.contains("alt text"))
        XCTAssertTrue(result.string.contains("\u{FFFC}"))
    }

    func testHtmlInlineRenderedAsPlainText() {
        let result = render("a <b>bold</b> c")
        XCTAssertTrue(result.string.contains("<b>"))
        XCTAssertTrue(result.string.contains("bold</b>"))
    }

    func testOnLinkTapReturningTrueIntercepts() {
        let view = MarkdownView(frame: .zero, textContainer: nil)
        var tapped: URL?
        view.onLinkTap = { url in tapped = url; return true }
        let url = URL(string: "https://example.com")!
        let shouldOpen = view.textView(
            view, shouldInteractWith: url, in: NSRange(location: 0, length: 1),
            interaction: .invokeDefaultAction)
        XCTAssertEqual(tapped, url)
        XCTAssertFalse(shouldOpen)
    }

    func testOnLinkTapReturningFalseFallsThrough() {
        let view = MarkdownView(frame: .zero, textContainer: nil)
        view.onLinkTap = { _ in false }
        let shouldOpen = view.textView(
            view, shouldInteractWith: URL(string: "https://example.com")!,
            in: NSRange(location: 0, length: 1), interaction: .invokeDefaultAction)
        XCTAssertTrue(shouldOpen)
    }

    func testNoHandlerUsesDefaultBehavior() {
        let view = MarkdownView(frame: .zero, textContainer: nil)
        let shouldOpen = view.textView(
            view, shouldInteractWith: URL(string: "https://example.com")!,
            in: NSRange(location: 0, length: 1), interaction: .invokeDefaultAction)
        XCTAssertTrue(shouldOpen)
    }
}
#endif
```

- [ ] **Step 2: 跑测试确认失败**

Run: `xcodebuild test -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:CommonMarkUITests/MarkdownViewLinkImageTests 2>&1 | grep -E "error:|Executed|failed" | tail -5`
Expected: 失败(link/image 无属性;onLinkTap 不存在 → 编译错误)。

- [ ] **Step 3: 渲染器追加** — 在 `// MARK: - 行内节点` 区块内(`visit(_ code:)` 之后)插入:

```swift
    override func visit(_ link: Link) {
        if let destination = link.destination, let url = URL(string: destination) {
            pushAttributes([.link: url])
            visitChildren(link)
            popAttributes()
        } else {
            // 非法 URL:不添加 .link,按普通文本显示
            visitChildren(link)
        }
    }

    override func visit(_ image: Image) {
        let attachment = NSTextAttachment()
        attachment.image = UIImage(systemName: "photo")
        attachment.bounds = CGRect(x: 0, y: -2, width: currentFont.pointSize, height: currentFont.pointSize)
        output.append(NSAttributedString(attachment: attachment))
        append(" ")
        pushAttributes([.foregroundColor: style.secondaryTextColor])
        visitChildren(image) // alt 文本
        popAttributes()
    }

    override func visit(_ htmlInline: HtmlInline) {
        append(htmlInline.literal ?? "")
    }

    override func visit(_ htmlBlock: HtmlBlock) {
        let start = output.length
        var text = htmlBlock.literal ?? ""
        while text.hasSuffix("\n") { text.removeLast() }
        append(text, overrides: [.foregroundColor: style.secondaryTextColor])
        endBlock(start: start)
    }
```

- [ ] **Step 4: MarkdownView 加链接回调** — 在 `MarkdownView.swift` 的 `import CommonMarkExtYAMLFrontMatter` 之后、类定义之前插入协议;在 `style` 属性之后插入两个属性;文件末尾追加 delegate 扩展。

协议(放在 `MarkdownView` 类定义之前):

```swift
/// 链接点击回调(Objective-C 用;Swift 侧优先用 onLinkTap)。
@objc public protocol MarkdownViewLinkDelegate: AnyObject {
    /// 返回 true 表示已处理(不再走默认打开行为);返回 false 走默认行为。
    @objc optional func markdownView(_ markdownView: MarkdownView, shouldOpenURL url: URL) -> Bool
}
```

属性(放在 `style` 属性声明之后):

```swift
    /// 链接点击拦截;返回 false 走默认行为(仅 Swift,OC 用 linkDelegate)。
    public var onLinkTap: ((URL) -> Bool)?

    /// OC 等价回调。
    @objc public weak var linkDelegate: (any MarkdownViewLinkDelegate)?
```

`commonInit()` 中 `isScrollEnabled = true` 之后加一行 `delegate = self`:

```swift
    private func commonInit() {
        isEditable = false
        isScrollEnabled = true
        delegate = self
        applyStyle()
    }
```

文件末尾(`#endif` 之前)追加:

```swift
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
        if let linkDelegate,
            linkDelegate.responds(to: #selector(MarkdownViewLinkDelegate.markdownView(_:shouldOpenURL:))),
            let handled = linkDelegate.markdownView?(self, shouldOpenURL: url)
        {
            return !handled
        }
        return true
    }
}
```

- [ ] **Step 5: 跑测试确认通过**

Run: `xcodebuild test -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:CommonMarkUITests 2>&1 | grep -E "error:|Executed|failed" | tail -5`
Expected: `Executed 22 tests, with 0 failures`

- [ ] **Step 6: Commit**

```bash
git add Sources/CommonMarkUI Tests/CommonMarkUITests
git -c user.name="opencode" -c user.email="opencode@local" commit -m "feat(ui): render links/images/html and add link tap callbacks"
```

---

### Task 8: 扩展渲染 — Strikethrough/Ins/表格/Alerts/脚注/YAML(TDD)

**Files:**
- Modify: `Sources/CommonMarkUI/AttributedStringRenderer.swift`
- Test: `Tests/CommonMarkUITests/MarkdownViewExtensionTests.swift`

- [ ] **Step 1: 写失败测试** — 新建 `Tests/CommonMarkUITests/MarkdownViewExtensionTests.swift`:

```swift
#if canImport(UIKit)
import XCTest
import UIKit
import CommonMarkUI

final class MarkdownViewExtensionTests: XCTestCase {

    private func render(_ markdown: String, style: MarkdownStyle = .defaultStyle) -> NSAttributedString {
        let view = MarkdownView(frame: .zero, textContainer: nil)
        view.style = style
        view.markdown = markdown
        return view.attributedText
    }

    private func attributes(of substring: String, in string: NSAttributedString) -> [NSAttributedString.Key: Any]? {
        let range = (string.string as NSString).range(of: substring)
        guard range.location != NSNotFound else { return nil }
        return string.attributes(at: range.location, effectiveRange: nil)
    }

    func testStrikethroughAttribute() {
        let result = render("~~gone~~")
        let value = attributes(of: "gone", in: result)?[.strikethroughStyle] as? Int
        XCTAssertEqual(value, NSUnderlineStyle.single.rawValue)
    }

    func testInsUnderlineAttribute() {
        let result = render("++new++")
        let value = attributes(of: "new", in: result)?[.underlineStyle] as? Int
        XCTAssertEqual(value, NSUnderlineStyle.single.rawValue)
    }

    func testTablePaddingAndAlignment() {
        let result = render("| Left | Right |\n|:-----|------:|\n| a | b |")
        XCTAssertTrue(result.string.contains("| Left | Right |"))
        XCTAssertTrue(result.string.contains("| a    |     b |"))
    }

    func testTableHeaderBoldAndSeparatorLineChar() {
        let result = render("| Left | Right |\n|:-----|------:|\n| a | b |")
        let font = attributes(of: "Left", in: result)?[.font] as? UIFont
        XCTAssertTrue(font!.fontDescriptor.symbolicTraits.contains(.traitBold))
        XCTAssertTrue(result.string.contains("─"))
    }

    func testAlertTitleColoredByType() {
        let result = render("> [!NOTE]\n> hello")
        XCTAssertTrue(result.string.contains("Note"))
        let color = attributes(of: "Note", in: result)?[.foregroundColor] as? UIColor
        XCTAssertEqual(color, .systemBlue)
        XCTAssertTrue(result.string.contains("hello"))
    }

    func testFootnoteSuperscriptAndDefinitionList() {
        let result = render("text[^a]\n\n[^a]: note")
        XCTAssertTrue(result.string.contains("[^1]"))
        let offset = attributes(of: "[^1]", in: result)?[.baselineOffset] as? CGFloat
        XCTAssertGreaterThan(offset ?? 0, 0)
        XCTAssertTrue(result.string.contains("[^1]: note"))
    }

    func testYamlFrontMatterNotRendered() {
        let result = render("---\nkey: value\n---\n\nbody")
        XCTAssertFalse(result.string.contains("key"))
        XCTAssertTrue(result.string.contains("body"))
    }
}
#endif
```

- [ ] **Step 2: 跑测试确认失败**

Run: `xcodebuild test -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:CommonMarkUITests/MarkdownViewExtensionTests 2>&1 | grep -E "error:|Executed|failed" | tail -5`
Expected: 7 个测试失败(删除线无 attribute、表格按段落原样输出等)。

- [ ] **Step 3: 渲染器改造(共 4 处编辑)**

**3a. 文件顶部 import 区追加**(`import CommonMarkExtTaskListItems` 之后):

```swift
import CommonMarkExtFootnotes
import CommonMarkExtGFMAlerts
import CommonMarkExtGFMStrikethrough
import CommonMarkExtGFMTables
import CommonMarkExtImageAttributes
import CommonMarkExtIns
import CommonMarkExtYAMLFrontMatter
```

**3b. 属性区追加**(`private var quoteDepth = 0` 之后):

```swift
    private var footnoteNumbers: [String: Int] = [:]
    private var footnoteOrder: [String] = []
    private var footnoteDefinitions: [String: FootnoteDefinition] = [:]
```

**3c. `render(_:)` 全量替换为**:

```swift
    func render(_ node: Node) -> NSAttributedString {
        collectFootnotes(node)
        node.accept(self)
        renderFootnoteDefinitions()
        trimTrailingNewlines()
        return output
    }
```

**3d. `visit(_ customNode:)` 全量替换,并追加 customBlock 分发与各私有方法**(放在 `renderTaskListMarker` 之后):

```swift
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

    // MARK: - 自定义块分发(扩展)

    override func visit(_ customBlock: CustomBlock) {
        switch customBlock {
        case let tableBlock as TableBlock:
            renderTable(tableBlock)
        case let alert as Alert:
            renderAlert(alert)
        case is FootnoteDefinition, is YamlFrontMatterBlock:
            break // 脚注定义统一在文末渲染;front matter 不渲染正文
        default:
            visitChildren(customBlock)
        }
    }

    // MARK: - 表格(GFMTables,等宽文本表)

    private func renderTable(_ tableBlock: TableBlock) {
        var header: [String] = []
        var alignments: [TableCell.Alignment?] = []
        var bodyRows: [[String]] = []

        var section = tableBlock.firstChild
        while let node = section {
            if node is TableHead, let row = node.firstChild {
                var cell = row.firstChild
                while let tableCell = cell as? TableCell {
                    header.append(plainText(of: tableCell))
                    alignments.append(tableCell.alignment)
                    cell = tableCell.next
                }
            } else if node is TableBody {
                var row = node.firstChild
                while let tableRow = row {
                    var texts: [String] = []
                    var cell = tableRow.firstChild
                    while let tableCell = cell as? TableCell {
                        texts.append(plainText(of: tableCell))
                        cell = tableCell.next
                    }
                    bodyRows.append(texts)
                    row = tableRow.next
                }
            }
            section = node.next
        }
        guard !header.isEmpty else { return }

        var widths = header.map { $0.count }
        for row in bodyRows {
            for (index, text) in row.enumerated() where index < widths.count {
                widths[index] = max(widths[index], text.count)
            }
        }

        func padded(_ text: String, width: Int, alignment: TableCell.Alignment?) -> String {
            let padding = width - text.count
            guard padding > 0 else { return text }
            switch alignment {
            case .right:
                return String(repeating: " ", count: padding) + text
            case .center:
                let left = padding / 2
                return String(repeating: " ", count: left) + text
                    + String(repeating: " ", count: padding - left)
            case .left, nil:
                return text + String(repeating: " ", count: padding)
            }
        }

        let start = output.length
        pushAttributes([.font: style.codeFont])
        pushAttributes([.font: Self.fontByAddingTraits(.traitBold, to: style.codeFont)])
        let headerCells = header.enumerated().map { padded($1, width: widths[$0], alignment: alignments[$0]) }
        append("| " + headerCells.joined(separator: " | ") + " |")
        popAttributes()
        append("\n")
        append("|-" + widths.map { String(repeating: "─", count: $0) }.joined(separator: "-|-") + "-|")
        append("\n")
        for row in bodyRows {
            let cells = (0..<widths.count).map { index -> String in
                let text = index < row.count ? row[index] : ""
                return padded(text, width: widths[index], alignment: alignments[index])
            }
            append("| " + cells.joined(separator: " | ") + " |")
            append("\n")
        }
        popAttributes()
        if output.length > start {
            output.addAttribute(
                .paragraphStyle, value: makeParagraphStyle(indent: 0),
                range: NSRange(location: start, length: output.length - start))
        }
    }

    /// 提取节点纯文本(用于表格列宽计算)。
    private func plainText(of node: Node) -> String {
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
            titleText = plainText(of: title)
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
```

**3e. 文件末尾(`#endif` 之前)追加收集器**:

```swift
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
```

- [ ] **Step 4: 跑测试确认通过**

Run: `xcodebuild test -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:CommonMarkUITests 2>&1 | grep -E "error:|Executed|failed" | tail -5`
Expected: `Executed 29 tests, with 0 failures`

- [ ] **Step 5: Commit**

```bash
git add Sources/CommonMarkUI Tests/CommonMarkUITests
git -c user.name="opencode" -c user.email="opencode@local" commit -m "feat(ui): render tables, alerts, footnotes, strikethrough/ins; skip front matter"
```

---

### Task 9: Demo app(Demo/MarkdownDemo)

手写独立 Xcode 工程(与库工程互不干扰),本地包引用仓库根,链接 `CommonMarkUI`。

**Files:**
- Create: `Demo/MarkdownDemo/MarkdownDemo.xcodeproj/project.pbxproj`
- Create: `Demo/MarkdownDemo/MarkdownDemo.xcodeproj/xcshareddata/xcschemes/MarkdownDemo.xcscheme`
- Create: `Demo/MarkdownDemo/Sources/AppDelegate.swift`
- Create: `Demo/MarkdownDemo/Sources/ExampleListViewController.swift`
- Create: `Demo/MarkdownDemo/Sources/ExampleDetailViewController.swift`
- Create: `Demo/MarkdownDemo/Sources/Examples.swift`
- Create: `Demo/MarkdownDemo/Sources/ObjcExampleViewController.h`
- Create: `Demo/MarkdownDemo/Sources/ObjcExampleViewController.m`
- Create: `Demo/MarkdownDemo/Sources/MarkdownDemo-Bridging-Header.h`

- [ ] **Step 1: project.pbxproj**(objectVersion 70,PBXFileSystemSynchronizedRootGroup 同步 Sources 目录;XCLocalSwiftPackageReference 指向仓库根):

```objc
// !$*UTF8*$!
{
	archiveVersion = 1;
	classes = {
	};
	objectVersion = 70;
	objects = {

/* Begin PBXBuildFile section */
		DD00000000000000000000A1 /* CommonMarkUI in Frameworks */ = {isa = PBXBuildFile; productRef = DD00000000000000000000A0 /* CommonMarkUI */; };
/* End PBXBuildFile section */

/* Begin PBXFileSystemSynchronizedRootGroup section */
		DD00000000000000000000B0 /* Sources */ = {isa = PBXFileSystemSynchronizedRootGroup; path = Sources; sourceTree = "<group>"; };
/* End PBXFileSystemSynchronizedRootGroup section */

/* Begin PBXFrameworksBuildPhase section */
		DD00000000000000000000C0 /* Frameworks */ = {
			isa = PBXFrameworksBuildPhase;
			buildActionMask = 2147483647;
			files = (
				DD00000000000000000000A1 /* CommonMarkUI in Frameworks */,
			);
			runOnlyForDeploymentPostprocessing = 0;
		};
/* End PBXFrameworksBuildPhase section */

/* Begin PBXGroup section */
		DD00000000000000000000D0 = {
			isa = PBXGroup;
			children = (
				DD00000000000000000000B0 /* Sources */,
				DD00000000000000000000D1 /* Frameworks */,
				DD00000000000000000000D2 /* Products */,
			);
			sourceTree = "<group>";
		};
		DD00000000000000000000D1 /* Frameworks */ = {
			isa = PBXGroup;
			children = (
			);
			name = Frameworks;
			sourceTree = "<group>";
		};
		DD00000000000000000000D2 /* Products */ = {
			isa = PBXGroup;
			children = (
				DD00000000000000000000D3 /* MarkdownDemo.app */,
			);
			name = Products;
			sourceTree = "<group>";
		};
/* End PBXGroup section */

/* Begin PBXNativeTarget section */
		DD00000000000000000000E0 /* MarkdownDemo */ = {
			isa = PBXNativeTarget;
			buildConfigurationList = DD00000000000000000000E1 /* Build configuration list for PBXNativeTarget "MarkdownDemo" */;
			buildPhases = (
				DD00000000000000000000E2 /* Sources */,
				DD00000000000000000000C0 /* Frameworks */,
				DD00000000000000000000E3 /* Resources */,
			);
			buildRules = (
			);
			dependencies = (
			);
			fileSystemSynchronizedGroups = (
				DD00000000000000000000B0 /* Sources */,
			);
			name = MarkdownDemo;
			packageProductDependencies = (
				DD00000000000000000000A0 /* CommonMarkUI */,
			);
			productName = MarkdownDemo;
			productReference = DD00000000000000000000D3 /* MarkdownDemo.app */;
			productType = "com.apple.product-type.application";
		};
/* End PBXNativeTarget section */

/* Begin PBXProject section */
		DD00000000000000000000F0 /* Project object */ = {
			isa = PBXProject;
			attributes = {
				BuildIndependentTargetsInParallel = 1;
				LastSwiftUpdateCheck = 2600;
				LastUpgradeCheck = 2600;
			};
			buildConfigurationList = DD00000000000000000000F1 /* Build configuration list for PBXProject "MarkdownDemo" */;
			compatibilityVersion = "Xcode 14.0";
			developmentRegion = en;
			hasScannedForEncodings = 0;
			knownRegions = (
				en,
				Base,
			);
			mainGroup = DD00000000000000000000D0;
			minimizedProjectReferenceProxies = 1;
			packageReferences = (
				DD0000000000000000000110 /* XCLocalSwiftPackageReference "../.." */,
			);
			preferredProjectObjectVersion = 77;
			productRefGroup = DD00000000000000000000D2 /* Products */;
			projectDirPath = "";
			projectRoot = "";
			targets = (
				DD00000000000000000000E0 /* MarkdownDemo */,
			);
		};
/* End PBXProject section */

/* Begin PBXResourcesBuildPhase section */
		DD00000000000000000000E3 /* Resources */ = {
			isa = PBXResourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
			);
			runOnlyForDeploymentPostprocessing = 0;
		};
/* End PBXResourcesBuildPhase section */

/* Begin PBXSourcesBuildPhase section */
		DD00000000000000000000E2 /* Sources */ = {
			isa = PBXSourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
			);
			runOnlyForDeploymentPostprocessing = 0;
		};
/* End PBXSourcesBuildPhase section */

/* Begin XCBuildConfiguration section */
		DD0000000000000000000100 /* Debug */ = {
			isa = XCBuildConfiguration;
			buildSettings = {
				ALWAYS_SEARCH_USER_PATHS = NO;
				CLANG_ANALYZER_NONNULL = YES;
				CLANG_ENABLE_MODULES = YES;
				CLANG_ENABLE_OBJC_ARC = YES;
				COPY_PHASE_STRIP = NO;
				DEBUG_INFORMATION_FORMAT = dwarf;
				ENABLE_STRICT_OBJC_MSGSEND = YES;
				ENABLE_TESTABILITY = YES;
				ENABLE_USER_SCRIPT_SANDBOXING = YES;
				GCC_C_LANGUAGE_STANDARD = gnu17;
				GCC_DYNAMIC_NO_PIC = NO;
				GCC_NO_COMMON_BLOCKS = YES;
				GCC_OPTIMIZATION_LEVEL = 0;
				GCC_PREPROCESSOR_DEFINITIONS = (
					"DEBUG=1",
					"$(inherited)",
				);
				IPHONEOS_DEPLOYMENT_TARGET = 16.0;
				MTL_ENABLE_DEBUG_INFO = INCLUDE_SOURCE;
				MTL_FAST_MATH = YES;
				ONLY_ACTIVE_ARCH = YES;
				SDKROOT = iphoneos;
				SWIFT_ACTIVE_COMPILATION_CONDITIONS = "DEBUG $(inherited)";
				SWIFT_OPTIMIZATION_LEVEL = "-Onone";
			};
			name = Debug;
		};
		DD0000000000000000000101 /* Release */ = {
			isa = XCBuildConfiguration;
			buildSettings = {
				ALWAYS_SEARCH_USER_PATHS = NO;
				CLANG_ANALYZER_NONNULL = YES;
				CLANG_ENABLE_MODULES = YES;
				CLANG_ENABLE_OBJC_ARC = YES;
				COPY_PHASE_STRIP = NO;
				DEBUG_INFORMATION_FORMAT = "dwarf-with-dsym";
				ENABLE_NS_ASSERTIONS = NO;
				ENABLE_STRICT_OBJC_MSGSEND = YES;
				ENABLE_USER_SCRIPT_SANDBOXING = YES;
				GCC_C_LANGUAGE_STANDARD = gnu17;
				GCC_NO_COMMON_BLOCKS = YES;
				IPHONEOS_DEPLOYMENT_TARGET = 16.0;
				MTL_ENABLE_DEBUG_INFO = NO;
				MTL_FAST_MATH = YES;
				SDKROOT = iphoneos;
				SWIFT_COMPILATION_MODE = wholemodule;
				SWIFT_OPTIMIZATION_LEVEL = "-O";
				VALIDATE_PRODUCT = YES;
			};
			name = Release;
		};
		DD0000000000000000000102 /* Debug */ = {
			isa = XCBuildConfiguration;
			buildSettings = {
				CODE_SIGN_STYLE = Automatic;
				CURRENT_PROJECT_VERSION = 1;
				GENERATE_INFOPLIST_FILE = YES;
				INFOPLIST_KEY_UIApplicationSupportsIndirectInputEvents = YES;
				INFOPLIST_KEY_UILaunchScreen_Generation = YES;
				INFOPLIST_KEY_UISupportedInterfaceOrientations_iPad = "UIInterfaceOrientationPortrait UIInterfaceOrientationPortraitUpsideDown UIInterfaceOrientationLandscapeLeft UIInterfaceOrientationLandscapeRight";
				INFOPLIST_KEY_UISupportedInterfaceOrientations_iPhone = "UIInterfaceOrientationPortrait UIInterfaceOrientationLandscapeLeft UIInterfaceOrientationLandscapeRight";
				LD_RUNPATH_SEARCH_PATHS = (
					"$(inherited)",
					"@executable_path/Frameworks",
				);
				MARKETING_VERSION = 1.0;
				PRODUCT_BUNDLE_IDENTIFIER = com.commonmarkswift.MarkdownDemo;
				PRODUCT_NAME = "$(TARGET_NAME)";
				SWIFT_OBJC_BRIDGING_HEADER = "Sources/MarkdownDemo-Bridging-Header.h";
				SWIFT_VERSION = 5.0;
				TARGETED_DEVICE_FAMILY = "1,2";
			};
			name = Debug;
		};
		DD0000000000000000000103 /* Release */ = {
			isa = XCBuildConfiguration;
			buildSettings = {
				CODE_SIGN_STYLE = Automatic;
				CURRENT_PROJECT_VERSION = 1;
				GENERATE_INFOPLIST_FILE = YES;
				INFOPLIST_KEY_UIApplicationSupportsIndirectInputEvents = YES;
				INFOPLIST_KEY_UILaunchScreen_Generation = YES;
				INFOPLIST_KEY_UISupportedInterfaceOrientations_iPad = "UIInterfaceOrientationPortrait UIInterfaceOrientationPortraitUpsideDown UIInterfaceOrientationLandscapeLeft UIInterfaceOrientationLandscapeRight";
				INFOPLIST_KEY_UISupportedInterfaceOrientations_iPhone = "UIInterfaceOrientationPortrait UIInterfaceOrientationLandscapeLeft UIInterfaceOrientationLandscapeRight";
				LD_RUNPATH_SEARCH_PATHS = (
					"$(inherited)",
					"@executable_path/Frameworks",
				);
				MARKETING_VERSION = 1.0;
				PRODUCT_BUNDLE_IDENTIFIER = com.commonmarkswift.MarkdownDemo;
				PRODUCT_NAME = "$(TARGET_NAME)";
				SWIFT_OBJC_BRIDGING_HEADER = "Sources/MarkdownDemo-Bridging-Header.h";
				SWIFT_VERSION = 5.0;
				TARGETED_DEVICE_FAMILY = "1,2";
			};
			name = Release;
		};
/* End XCBuildConfiguration section */

/* Begin XCConfigurationList section */
		DD00000000000000000000F1 /* Build configuration list for PBXProject "MarkdownDemo" */ = {
			isa = XCConfigurationList;
			buildConfigurations = (
				DD0000000000000000000100 /* Debug */,
				DD0000000000000000000101 /* Release */,
			);
			defaultConfigurationIsVisible = 0;
			defaultConfigurationName = Release;
		};
		DD00000000000000000000E1 /* Build configuration list for PBXNativeTarget "MarkdownDemo" */ = {
			isa = XCConfigurationList;
			buildConfigurations = (
				DD0000000000000000000102 /* Debug */,
				DD0000000000000000000103 /* Release */,
			);
			defaultConfigurationIsVisible = 0;
			defaultConfigurationName = Release;
		};
/* End XCConfigurationList section */

/* Begin XCLocalSwiftPackageReference section */
		DD0000000000000000000110 /* XCLocalSwiftPackageReference "../.." */ = {
			isa = XCLocalSwiftPackageReference;
			relativePath = "../..";
		};
/* End XCLocalSwiftPackageReference section */

/* Begin XCSwiftPackageProductDependency section */
		DD00000000000000000000A0 /* CommonMarkUI */ = {
			isa = XCSwiftPackageProductDependency;
			productName = CommonMarkUI;
		};
/* End XCSwiftPackageProductDependency section */

	};
	rootObject = DD00000000000000000000F0 /* Project object */;
}
```

- [ ] **Step 2: xcscheme** — `Demo/MarkdownDemo/MarkdownDemo.xcodeproj/xcshareddata/xcschemes/MarkdownDemo.xcscheme`:

```xml
<?xml version="1.0" encoding="UTF-8"?>
<Scheme
   LastUpgradeVersion = "2600"
   version = "1.7">
   <BuildAction
      parallelizeBuildables = "YES"
      buildImplicitDependencies = "YES">
      <BuildActionEntries>
         <BuildActionEntry
            buildForTesting = "YES"
            buildForRunning = "YES"
            buildForProfiling = "YES"
            buildForArchiving = "YES"
            buildForAnalyzing = "YES">
            <BuildableReference
               BuildableIdentifier = "primary"
               BlueprintIdentifier = "DD00000000000000000000E0"
               BuildableName = "MarkdownDemo.app"
               BlueprintName = "MarkdownDemo"
               ReferencedContainer = "container:MarkdownDemo.xcodeproj">
            </BuildableReference>
         </BuildActionEntry>
      </BuildActionEntries>
   </BuildAction>
   <TestAction
      buildConfiguration = "Debug"
      selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB"
      selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB"
      shouldUseLaunchSchemeArgsEnv = "YES">
      <Testables>
      </Testables>
   </TestAction>
   <LaunchAction
      buildConfiguration = "Debug"
      selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB"
      selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB"
      launchStyle = "0"
      useCustomWorkingDirectory = "NO"
      ignoresPersistentStateOnLaunch = "NO"
      debugDocumentVersioning = "YES"
      debugServiceExtension = "internal"
      allowLocationSimulation = "YES">
      <BuildableProductRunnable
         runnableDebuggingMode = "0">
         <BuildableReference
            BuildableIdentifier = "primary"
            BlueprintIdentifier = "DD00000000000000000000E0"
            BuildableName = "MarkdownDemo.app"
            BlueprintName = "MarkdownDemo"
            ReferencedContainer = "container:MarkdownDemo.xcodeproj">
         </BuildableReference>
      </BuildableProductRunnable>
   </LaunchAction>
   <ProfileAction
      buildConfiguration = "Release"
      shouldUseLaunchSchemeArgsEnv = "YES"
      savedToolIdentifier = ""
      useCustomWorkingDirectory = "NO"
      debugDocumentVersioning = "YES">
      <BuildableProductRunnable
         runnableDebuggingMode = "0">
         <BuildableReference
            BuildableIdentifier = "primary"
            BlueprintIdentifier = "DD00000000000000000000E0"
            BuildableName = "MarkdownDemo.app"
            BlueprintName = "MarkdownDemo"
            ReferencedContainer = "container:MarkdownDemo.xcodeproj">
         </BuildableReference>
      </BuildableProductRunnable>
   </ProfileAction>
   <AnalyzeAction
      buildConfiguration = "Debug">
   </AnalyzeAction>
   <ArchiveAction
      buildConfiguration = "Release"
      revealArchiveInOrganizer = "YES">
   </ArchiveAction>
</Scheme>
```

- [ ] **Step 3: AppDelegate.swift**

```swift
import UIKit

@main final class AppDelegate: UIResponder, UIApplicationDelegate {

    var window: UIWindow?

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        let window = UIWindow(frame: UIScreen.main.bounds)
        window.rootViewController = UINavigationController(rootViewController: ExampleListViewController())
        window.makeKeyAndVisible()
        self.window = window
        return true
    }
}
```

- [ ] **Step 4: ExampleListViewController.swift**

```swift
import UIKit

/// 示例列表:点击 cell 进入对应 markdown 渲染详情;最后一行为 OC 调用示例。
final class ExampleListViewController: UITableViewController {

    private let objcRowTitle = "Objective-C 调用示例"

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "MarkdownView 示例"
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "cell")
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        Examples.all.count + 1
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "cell", for: indexPath)
        var content = cell.defaultContentConfiguration()
        content.text = indexPath.row < Examples.all.count ? Examples.all[indexPath.row].title : objcRowTitle
        cell.contentConfiguration = content
        cell.accessoryType = .disclosureIndicator
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        if indexPath.row < Examples.all.count {
            let example = Examples.all[indexPath.row]
            navigationController?.pushViewController(
                ExampleDetailViewController(title: example.title, markdown: example.markdown),
                animated: true)
        } else {
            navigationController?.pushViewController(ObjcExampleViewController(), animated: true)
        }
    }
}
```

- [ ] **Step 5: ExampleDetailViewController.swift**

```swift
import UIKit
import CommonMarkUI

/// 详情页:全屏 MarkdownView 展示一段 markdown。
final class ExampleDetailViewController: UIViewController {

    private let markdownText: String
    private let markdownView = MarkdownView(frame: .zero, textContainer: nil)

    init(title: String, markdown: String) {
        self.markdownText = markdown
        super.init(nibName: nil, bundle: nil)
        self.title = title
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        markdownView.frame = view.bounds
        markdownView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        markdownView.markdown = markdownText
        view.addSubview(markdownView)
    }
}
```

- [ ] **Step 6: Examples.swift**

```swift
/// 示例 markdown 常量。
enum Examples {
    static let all: [(title: String, markdown: String)] = [
        ("标题与强调", """
        # 一级标题
        ## 二级标题
        ### 三级标题
        正文 **粗体** *斜体* ***粗斜体*** `行内代码`。
        """),
        ("列表", """
        - 无序项一
        - 无序项二
          - 嵌套项
        1. 有序项一
        2. 有序项二
        """),
        ("任务清单", """
        - [x] 已完成事项
        - [ ] 待办事项
        - [ ] 再一条待办
        """),
        ("代码", """
        行内 `let a = 1` 示例。

        ```swift
        func hello() {
            print("Hello, Markdown!")
        }
        ```
        """),
        ("引用与分隔线", """
        > 引用第一段。
        > 引用第二段。

        上文与下文之间有一条分隔线:

        ---
        """),
        ("表格", """
        | 名称 | 价格 | 库存 |
        |:-----|-----:|-----:|
        | 苹果 | 3.5 | 100 |
        | 香蕉 | 2.0 | 50 |
        """),
        ("Alerts", """
        > [!NOTE]
        > 这是一条提示。

        > [!WARNING]
        > 这是一条警告。
        """),
        ("删除线与下划线", """
        ~~已删除的内容~~ 与 ++新插入的内容++。
        """),
        ("链接与图片", """
        [CommonMark 官网](https://commonmark.org) 与自动链接 www.example.com。

        ![示例图片](image.png)
        """),
        ("脚注", """
        这是一段带脚注的文字[^note]。

        [^note]: 脚注内容在文末显示。
        """),
        ("混合长文", """
        # 混合示例

        一段包含 **粗体**、[链接](https://example.com) 和 `代码` 的正文。

        > [!TIP]
        > 提示块里也可以有 **强调**。

        | 列 A | 列 B |
        |-----|-----|
        | 1 | 2 |

        - [x] 任务一
        - [ ] 任务二

        ```swift
        let markdown = "Hello"
        ```

        结尾带脚注[^1]。

        [^1]: 混合示例的脚注。
        """),
    ]
}
```

- [ ] **Step 7: ObjcExampleViewController.h**

```objc
#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

/// Objective-C 调用 MarkdownView 的示例页。
@interface ObjcExampleViewController : UIViewController
@end

NS_ASSUME_NONNULL_END
```

- [ ] **Step 8: ObjcExampleViewController.m**(Swift 类经 Swift 生成的兼容头 `<CommonMarkUI/CommonMarkUI-Swift.h>` 引入;bridging header 方向相反,是把本 OC 类暴露给 Swift):

```objc
#import "ObjcExampleViewController.h"
#import <CommonMarkUI/CommonMarkUI-Swift.h>

@implementation ObjcExampleViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"OC 调用示例";
    self.view.backgroundColor = UIColor.systemBackgroundColor;

    MarkdownView *markdownView = [[MarkdownView alloc] initWithFrame:self.view.bounds];
    markdownView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;

    MarkdownStyle *style = MarkdownStyle.defaultStyle;
    style.paragraphSpacing = 12;
    markdownView.style = style;

    markdownView.markdown = @"# Objective-C\n\n"
        @"由 **ObjcExampleViewController.m** 创建并渲染。\n\n"
        @"- [x] OC 设置 markdown\n"
        @"- [x] OC 调整 style\n\n"
        @"[链接](https://example.com)";

    [self.view addSubview:markdownView];
}

@end
```

- [ ] **Step 9: MarkdownDemo-Bridging-Header.h**(把 OC 页面暴露给 Swift 的 ExampleListViewController):

```objc
#import "ObjcExampleViewController.h"
```

- [ ] **Step 10: 模拟器构建验证**

Run: `xcodebuild -project Demo/MarkdownDemo/MarkdownDemo.xcodeproj -scheme MarkdownDemo -destination 'platform=iOS Simulator,name=iPhone 17' build 2>&1 | tail -3`
Expected: `BUILD SUCCEEDED`

- [ ] **Step 11: Commit**

```bash
git add Demo
git -c user.name="opencode" -c user.email="opencode@local" commit -m "feat(demo): add iOS demo app with Swift and Objective-C examples"
```

---

### Task 10: 全量验证与收尾

- [ ] **Step 1: SPM macOS 构建+全部测试(UIKit target 在 macOS 编译为空)**

Run: `swift build 2>&1 | tail -1 && swift test 2>&1 | grep -E "error:|failed" | head -5; echo "swift test exit: $?"`
Expected: `Build complete!`;无 error/failed 行。

- [ ] **Step 2: iOS 模拟器全量测试(库工程所有 bundle,含既有 11 个)**

Run: `xcodebuild test -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17' 2>&1 | grep -E "error:|TEST FAILED|TEST SUCCEEDED|Executed.*tests" | tail -15`
Expected: 各 bundle `Executed ... 0 failures`,无 TEST FAILED。

- [ ] **Step 3: Demo 构建复核**

Run: `xcodebuild -project Demo/MarkdownDemo/MarkdownDemo.xcodeproj -scheme MarkdownDemo -destination 'platform=iOS Simulator,name=iPhone 17' build 2>&1 | tail -1`
Expected: `BUILD SUCCEEDED`

- [ ] **Step 4: spec 对照检查**

逐条核对 `docs/superpowers/specs/2026-08-14-markdown-view-ios-design.md` 工程改动清单 1–5 与组件设计各项(MarkdownView 四成员、MarkdownStyle 全部属性、渲染器各语法行为、Demo 三页面、测试六点)均已落地;非目标(网络图片/编辑/macOS AppKit/表格边框/UI 自动化)未做。如有遗漏,补做并提交。

- [ ] **Step 5: 工作区收尾**

Run: `git status --short`
Expected: 仅剩可忽略的噪声(如 xcuserstate);如有遗漏文件则 `git add` 并按对应 task 的 message 风格补提交。

---

## Self-Review 记录(计划作者已完成)

- **Spec 覆盖**:工程改动清单 1→Task 2;2→Tasks 4–8;3→Tasks 4–8(测试);4→Task 9;5→Tasks 1+3。组件设计:MarkdownView 四成员(Task 5+7)、style 重渲染(Task 5 didSet)、OC 调用形态(Task 9 Step 8);渲染器各语法行为(Task 5/6/7/8 一一对应设计列表,含 YAML 不渲染、HtmlInline 原样、图片占位+alt、表格等宽+对齐填充、Alerts 五色、脚注上标+文末定义)。测试六点:标题阶梯(T5)、trait 断言(T5)、link 值(T7)、表格填充(T8)、☑/☐(T6)、paragraphSpacing(T5)。
- **Placeholder 扫描**:无 TBD/TODO;所有代码步骤含完整代码;xcodebuild 命令含具体 destination(iPhone 17 已确认存在)。
- **类型一致性**:`ListContext`(ordered/nextIndex)、`makeParagraphStyle(indent:)`、`blockIndent`、`fontByAddingTraits(_:to:)`(static)、`plainText(of:)`、`alertColors`、`footnoteNumbers/Order/Definitions` 在 Task 5 定义、Task 6/8 使用,签名一致;`renderTaskListMarker` Task 6 定义、Task 8 在 switch 中复用;`FootnoteCollector` 文件内 private 类。

## 执行偏差记录(执行后补记)

1. **Task 6 期间发现并修复 paragraphStyle 丢失问题**:UITextView/TextKit 会将段落属性修正到整段范围,样式只覆盖片段(不含 marker 前缀与结尾换行)时被丢弃。实现改为 `blockStart()`(消费列表 marker 前缀)+ `endBlock` 先补换行再整段应用样式。
2. **Task 7 非法 URL 判定**:现代 Foundation 的 `URL(string:)` 会自动百分号编码而非返回 nil(如 "ht tp" → "ht%20tp"),实现改为 `linkURL(from:)`:destination 含空白或为空视为非法。
3. **Task 9 OC 引用 Swift 类**:SPM 静态库产物不安装 `<CommonMarkUI/CommonMarkUI-Swift.h>`;demo target 增加 `HEADER_SEARCH_PATHS = "$(OBJROOT)/commonmark-swift.build/$(CONFIGURATION)$(EFFECTIVE_PLATFORM_NAME)/CommonMarkUI.build/Objects-normal/$(CURRENT_ARCH)"`,.m 文件用 `#import "CommonMarkUI-Swift.h"`。bridging header 仅用于把 OC 页面暴露给 Swift。
4. **Task 10 范围扩展(用户批准)**:全量 iOS 测试暴露核心库级缺陷——`Node` dealloc 沿 `next`/`firstChild` 强引用链级联递归,病态输入(40k 兄弟/50k 嵌套)在栈较小的环境 SIGSEGV。修复:`Node.deinit` 用显式栈迭代拆链(`isKnownUniquelyReferenced` 跳过外部仍持有的节点),并新增两个小栈线程回归测试。详见 commit `1d92198`。
5. `.gitignore` 原排除全部 `*.xcodeproj/`,为 Demo 工程增加例外并入库。



