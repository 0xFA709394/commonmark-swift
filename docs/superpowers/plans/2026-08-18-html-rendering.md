# HTML 解析渲染支持(内化 DTCoreText)实现计划

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 按 `docs/superpowers/specs/2026-08-18-html-rendering-design.md` 内化 DTCoreText 的 HTML 显示能力,使 MarkdownView 支持渲染 HtmlBlock 与 HtmlInline。

**Architecture:** XMLKit HTML 解析器(libxml2 SAX,4 Swift 文件 + C 桥)内化进 CommonMark(内部能力,不新增公开产品);DTCoreText `HTMLAttributedStringBuilder` 依赖链(~50 文件)内化进 CommonMarkUI(全部包在 `#if canImport(UIKit)`)。渲染器在段落/标题级检测 HtmlInline,把整段行内容序列化为 HTML 交 builder 统一构建;HtmlBlock 直接交 builder。

**Tech Stack:** Swift 5.9(tools)/ Xcode 26.5、libxml2(Apple SDK 自带,已验证 macOS 与 iPhoneSimulator SDK 均含头文件)、SPM、XCTest。

## 仓库关键事实(执行时不要重新探索)

- 源代码位置(均为本地文件,用 cp/sed 内化):
  - C 桥:`DTCoreText/.build/checkouts/XMLKit/Sources/CHTMLParser/`(`HTMLParserBridge.c` 258 行 + `include/DTHTMLParser-Bridging-Header.h` 56 行 + `include/module.modulemap`)
  - Swift 解析器:`DTCoreText/.build/checkouts/XMLKit/Sources/HTMLParser/`(4 文件,487 行;`import CHTMLParser` 需改为 `import CommonMarkHTMLParserC`)
  - builder 链:`DTCoreText/Sources/DTCoreText/*.swift`(`import HTMLParser` 需改为 `import CommonMark`)+ `default.css`
- `HTMLAttributedStringBuilder` API:`init?(html: Data, options: [String: Any]?)`、`generatedAttributedString() -> NSAttributedString?`(同步版,内部 Task.detached+semaphore,主线程安全)。
- 选项常量(String 键,定义于内化后的 DTCoreTextConstants.swift):`DTDefaultFontFamily`(String)、`DTDefaultFontSize`(Double)、`DTDefaultTextColor`(UIColor)、`DTDefaultLinkColor`(UIColor)。链接 attribute 即系统 `.link`("NSLink"),现有 onLinkTap 自然生效。
- default.css 加载:`#if SWIFT_PACKAGE` 下 `Bundle.module.path(forResource: "default", ofType: "css")`(顶层);框架构建下 `Bundle(for:).path(...)`。**故 default.css 必须放 `Sources/CommonMarkUI/default.css`(target 根),SPM `.copy("default.css")` 后位于 Bundle.module 顶层;Xcode 同步目录自动进 framework 资源。**
- 现有渲染器(`Sources/CommonMarkUI/AttributedStringRenderer.swift`)要点:`visit(_ paragraph:)`/`visit(_ heading:)` 用 `blockStart()` 开头、`endBlock(start:)` 收尾;`append(_:overrides:)`;`static func linkURL(from: String) -> URL?` 已存在(含空白判定);`htmlBlock` 现状为纯文本+`endBlock`。
- `visit(_ customNode:)` 已分发扩展节点;`plainText(of:)` 已存在。
- 测试:iOS 模拟器 `iPhone 17`,命令 `xcodebuild test -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:CommonMarkUITests 2>&1 | grep -E "error:|Executed|failed" | tail -6`;macOS `swift test`。
- 提交:`git -c user.name="opencode" -c user.email="opencode@local" commit -m "..."`。
- `etc/generate-xcodeproj.py`:`EXTRA_SETTINGS` 字典存 target 级追加 build settings;TARGETS 为元组列表。pbxproj 中 C framework 的 modulemap 用 `MODULEMAP_FILE` 指向源码内 modulemap。

---

### Task 1: 内化 HTML 解析器(C 桥 + XMLKit Swift)+ 双端验证

**Files:**
- Create: `Sources/CommonMarkHTMLParserC/HTMLParserBridge.c`、`Sources/CommonMarkHTMLParserC/include/DTHTMLParser-Bridging-Header.h`、`Sources/CommonMarkHTMLParserC/include/module.modulemap`
- Create: `Sources/CommonMark/parser/html/HTMLParser.swift`、`HTMLParserDelegate.swift`、`HTMLParserDelegateAdapter.swift`、`HTMLParserEvent.swift`
- Modify: `Package.swift`
- Modify: `etc/generate-xcodeproj.py`
- Test: `Tests/CommonMarkTests/test/HTMLParserSmokeTests.swift`

- [ ] **Step 1: 复制 C 桥与 Swift 解析器**

```bash
mkdir -p Sources/CommonMarkHTMLParserC/include Sources/CommonMark/parser/html
cp DTCoreText/.build/checkouts/XMLKit/Sources/CHTMLParser/HTMLParserBridge.c Sources/CommonMarkHTMLParserC/
cp DTCoreText/.build/checkouts/XMLKit/Sources/CHTMLParser/include/DTHTMLParser-Bridging-Header.h Sources/CommonMarkHTMLParserC/include/
sed 's/module CHTMLParser/module CommonMarkHTMLParserC/' DTCoreText/.build/checkouts/XMLKit/Sources/CHTMLParser/include/module.modulemap > Sources/CommonMarkHTMLParserC/include/module.modulemap
cp DTCoreText/.build/checkouts/XMLKit/Sources/HTMLParser/*.swift Sources/CommonMark/parser/html/
sed -i '' 's/^import CHTMLParser$/import CommonMarkHTMLParserC/' Sources/CommonMark/parser/html/*.swift
head -3 Sources/CommonMarkHTMLParserC/include/module.modulemap
```

Expected 输出: `module CommonMarkHTMLParserC {`

- [ ] **Step 2: Package.swift — 新增 C target 并让 CommonMark 依赖**

`.target(name: "CommonMark",` 之前插入:

```swift
        .target(
            name: "CommonMarkHTMLParserC",
            linkerSettings: [.linkedLibrary("xml2")]
        ),
```

`name: "CommonMark"` 的 target 改为:

```swift
        .target(
            name: "CommonMark",
            dependencies: ["CommonMarkHTMLParserC"],
            resources: [.copy("Resources/entities.txt")]
        ),
```

- [ ] **Step 3: SPM 构建验证(macOS)**

Run: `swift build 2>&1 | tail -2`
Expected: `Build complete!`(C 桥经 isysroot 找到 SDK 内 libxml2 头文件)

- [ ] **Step 4: 解析器冒烟测试** — 新建 `Tests/CommonMarkTests/test/HTMLParserSmokeTests.swift`:

```swift
import XCTest
import CommonMark

/// 内化 HTML 解析器(源自 XMLKit/libxml2 SAX)冒烟测试:验证 C 桥接线正确。
final class HTMLParserSmokeTests: XCTestCase {

    func testParsesSimpleDocument() async {
        let parser = HTMLParser(data: Data("<p>Hello <b>World</b></p>".utf8), encoding: .utf8)
        var events: [HTMLParserEvent] = []
        for await event in parser.parseEvents() {
            events.append(event)
        }
        XCTAssertTrue(events.contains(.startDocument))
        XCTAssertTrue(events.contains(.startElement(name: "p", attributes: [:])))
        XCTAssertTrue(events.contains(.characters("Hello ")))
        XCTAssertTrue(events.contains(.startElement(name: "b", attributes: [:])))
        XCTAssertTrue(events.contains(.characters("World")))
        XCTAssertTrue(events.contains(.endElement(name: "b")))
        XCTAssertTrue(events.contains(.endElement(name: "p")))
        XCTAssertTrue(events.contains(.endDocument))
    }

    func testMalformedHtmlRecovered() async {
        let parser = HTMLParser(data: Data("<div><span>unclosed".utf8), encoding: .utf8)
        var events: [HTMLParserEvent] = []
        for await event in parser.parseEvents() {
            events.append(event)
        }
        XCTAssertTrue(events.contains(.characters("unclosed")))
        XCTAssertTrue(events.contains(.endDocument))
    }
}
```

- [ ] **Step 5: 跑测试**

Run: `swift test --filter HTMLParserSmokeTests 2>&1 | grep -E "error:|passed|failed|Executed" | head -6`
Expected: `Executed 2 tests, with 0 failures`

- [ ] **Step 6: generate-xcodeproj.py — 注册 C target**

EXTRA_SETTINGS 字典中(`"CommonMarkTestUtil"` 条目之后)追加:

```python
    "CommonMarkHTMLParserC": (
        'MODULEMAP_FILE = "$(SRCROOT)/Sources/CommonMarkHTMLParserC/include/module.modulemap";\n'
        '\t\t\t\tOTHER_LDFLAGS = "-lxml2";'
    ),
```

TARGETS 列表首行(`("CommonMark", ...)` 之前)插入,并给 CommonMark 加依赖:

```python
    ("CommonMarkHTMLParserC", "Sources/CommonMarkHTMLParserC", "framework", []),
    ("CommonMark", "Sources/CommonMark", "framework", ["CommonMarkHTMLParserC"]),
```

(即原 `("CommonMark", "Sources/CommonMark", "framework", []),` 一行替换为上面两行。)

- [ ] **Step 7: 重新生成工程并双端验证**

```bash
python3 etc/generate-xcodeproj.py
xcodebuild -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=macOS' build 2>&1 | tail -1
xcodebuild -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17' build 2>&1 | tail -1
```

Expected: 两个 `BUILD SUCCEEDED`。

- [ ] **Step 8: Commit**

```bash
git add Package.swift Sources/CommonMarkHTMLParserC Sources/CommonMark/parser etc/generate-xcodeproj.py CommonMark.xcodeproj Tests/CommonMarkTests
git -c user.name="opencode" -c user.email="opencode@local" commit -m "feat(core): internalize libxml2-based HTML parser (from XMLKit)"
```

---

### Task 2: 内化 DTCoreText builder 链(编译驱动收敛)

**Files:**
- Create: `Sources/CommonMarkUI/html/`(~50 个 Swift 文件)、`Sources/CommonMarkUI/default.css`
- Modify: `Package.swift`(CommonMarkUI 加 resource)

- [ ] **Step 1: 复制候选文件并做机械转换**

候选清单(52 个,源自粗估闭包剔除输出侧后):

```
AnchorHTMLElement.swift AttributedString+DTCoreText.swift BreakHTMLElement.swift
BuilderState+Tables.swift BuilderState.swift CSSStylesheet.swift
CoreTextFontCollection.swift CoreTextFontDescriptor.swift CoreTextParagraphStyle.swift
DTColorFunctions.swift DTCoreTextConstants.swift DTCoreTextFunctions.swift DTEdgeInsets.swift
DTHTMLElementClearStyle.swift DTHTMLElementDisplayStyle.swift DTHTMLElementFloatStyle.swift
DTHTMLElementFontVariant.swift DTImage+HTML.swift DTTextList.swift
DTTextListCustomMarker.swift DTTextListPosition.swift Dictionary+DTCoreText.swift
HTMLAttributedStringBuilder.swift HTMLElement.swift HTMLParserNode.swift HTMLParserTextNode.swift
HorizontalRuleHTMLElement.swift IframeTextAttachment.swift ImageTextAttachment.swift
ListItemHTMLElement.swift NSAttributedString+DTCoreText.swift NSAttributedString+SmallCaps.swift
NSCoder+DTCompatibility.swift NSDictionary+DTCoreText.swift NSMutableAttributedString+HTML.swift
NSMutableString+HTML.swift NSCharacterSet+HTML.swift NSNumber+RomanNumerals.swift
NSString+CSS.swift NSString+HTML.swift NSString+Paragraphs.swift ObjectTextAttachment.swift
String+CSS.swift StylesheetHTMLElement.swift TextAttachment.swift TextAttachmentDrawing.swift
TextAttachmentHTMLElement.swift TextAttachmentHTMLPersistence.swift TextAttachmentVerticalAlignment.swift
TextBlock.swift TextHTMLElement.swift TextTable.swift TextTableBlock.swift UIFont+DTCoreText.swift
VideoTextAttachment.swift
```

转换脚本(完整;包裹 `#if canImport(UIKit)`、修正 import、保留版权头):

```bash
mkdir -p Sources/CommonMarkUI/html
cp DTCoreText/Sources/DTCoreText/default.css Sources/CommonMarkUI/default.css
python3 - <<'EOF'
import os
LIST = """AnchorHTMLElement.swift AttributedString+DTCoreText.swift BreakHTMLElement.swift
BuilderState+Tables.swift BuilderState.swift CSSStylesheet.swift
CoreTextFontCollection.swift CoreTextFontDescriptor.swift CoreTextParagraphStyle.swift
DTColorFunctions.swift DTCoreTextConstants.swift DTCoreTextFunctions.swift DTEdgeInsets.swift
DTHTMLElementClearStyle.swift DTHTMLElementDisplayStyle.swift DTHTMLElementFloatStyle.swift
DTHTMLElementFontVariant.swift DTImage+HTML.swift DTTextList.swift
DTTextListCustomMarker.swift DTTextListPosition.swift Dictionary+DTCoreText.swift
HTMLAttributedStringBuilder.swift HTMLElement.swift HTMLParserNode.swift HTMLParserTextNode.swift
HorizontalRuleHTMLElement.swift IframeTextAttachment.swift ImageTextAttachment.swift
ListItemHTMLElement.swift NSAttributedString+DTCoreText.swift NSAttributedString+SmallCaps.swift
NSCoder+DTCompatibility.swift NSDictionary+DTCoreText.swift NSMutableAttributedString+HTML.swift
NSMutableString+HTML.swift NSCharacterSet+HTML.swift NSNumber+RomanNumerals.swift
NSString+CSS.swift NSString+HTML.swift NSString+Paragraphs.swift ObjectTextAttachment.swift
String+CSS.swift StylesheetHTMLElement.swift TextAttachment.swift TextAttachmentDrawing.swift
TextAttachmentHTMLElement.swift TextAttachmentHTMLPersistence.swift TextAttachmentVerticalAlignment.swift
TextBlock.swift TextHTMLElement.swift TextTable.swift TextTableBlock.swift UIFont+DTCoreText.swift
VideoTextAttachment.swift""".split()
src = "DTCoreText/Sources/DTCoreText"
dst = "Sources/CommonMarkUI/html"
for name in LIST:
    text = open(os.path.join(src, name), encoding="utf-8").read()
    text = text.replace("import HTMLParser", "import CommonMark")
    with open(os.path.join(dst, name), "w", encoding="utf-8") as f:
        f.write("#if canImport(UIKit)\n" + text + "\n#endif\n")
print("copied", len(LIST))
EOF
```

- [ ] **Step 2: Package.swift — CommonMarkUI 加 resource**

`name: "CommonMarkUI"` 的 target 尾部改为:

```swift
        .target(
            name: "CommonMarkUI",
            dependencies: [
                "CommonMark", "CommonMarkExtGFMStrikethrough", "CommonMarkExtIns",
                "CommonMarkExtHeadingAnchor", "CommonMarkExtTaskListItems",
                "CommonMarkExtImageAttributes", "CommonMarkExtAutolink",
                "CommonMarkExtYAMLFrontMatter", "CommonMarkExtGFMTables",
                "CommonMarkExtGFMAlerts", "CommonMarkExtFootnotes",
            ],
            resources: [.copy("default.css")]
        ),
```

- [ ] **Step 3: 编译驱动收敛(macOS 侧不可用,直接用 iOS 构建)**

注意:html/ 文件全部包在 `#if canImport(UIKit)`,macOS 的 `swift build` 编译不到它们;收敛用 iOS 模拟器构建:

Run: `xcodebuild -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17' build 2>&1 | grep -E "error:" | head -20`

收敛规则(逐条处理编译错误,直至 BUILD SUCCEEDED):

1. `cannot find type 'Xxx'`/ `cannot find 'xxx' in scope` → 在 `DTCoreText/Sources/DTCoreText/` 中 `grep -l "class Xxx\|struct Xxx\|enum Xxx\|func xxx"`,把对应文件按 Step 1 同样方式(包裹+替换 import)补入 `Sources/CommonMarkUI/html/`;若是 UI 组件类(AttributedTextView/LazyImageView/LinkButton/Accessibility*/DictationPlaceholder*/TiledLayer*),改为**删除引用点**(一般是被引文件里用于展示的扩展方法,删除该扩展/方法即可)。
2. 某文件错误级联过多(>5 个)且属输出侧(生成 HTML 而非解析渲染,如 htmlString()/HTMLWriter)→ 从 html/ 删除该文件,并删除其他文件对它的引用点。
3. 每处理一批,重新构建;把补入/删除的文件名记录在 commit message 中。

Expected: 最终 `BUILD SUCCEEDED`。

- [ ] **Step 4: 回归 — 既有测试全绿(行为应零变化)**

Run: `xcodebuild test -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:CommonMarkUITests 2>&1 | grep -E "error:|Executed|failed" | tail -4`
Expected: `Executed 29 tests, with 0 failures`

同时 `swift test 2>&1 | grep -cE "error:|failed"` → `0`。

- [ ] **Step 5: Commit**

```bash
git add Package.swift Sources/CommonMarkUI
git -c user.name="opencode" -c user.email="opencode@local" commit -m "feat(ui): internalize DTCoreText HTML attributed-string builder chain"
```

---

### Task 3: 行内 HTML 路径 — HtmlInlineSerializer + 渲染器接入(TDD)

**Files:**
- Create: `Sources/CommonMarkUI/HtmlInlineSerializer.swift`
- Modify: `Sources/CommonMarkUI/AttributedStringRenderer.swift`
- Test: `Tests/CommonMarkUITests/MarkdownViewHtmlTests.swift`
- Modify: `Tests/CommonMarkUITests/MarkdownViewCoreTests.swift`(改写 testHtmlInlineRenderedAsPlainText)

- [ ] **Step 1: 写失败测试** — 新建 `Tests/CommonMarkUITests/MarkdownViewHtmlTests.swift`:

```swift
#if canImport(UIKit)
import XCTest
import UIKit
import CommonMarkUI

final class MarkdownViewHtmlTests: XCTestCase {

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

    func testInlineHtmlBoldRendersWithoutTags() {
        let result = render("a <b>bold</b> c")
        XCTAssertTrue(result.string.contains("bold"))
        XCTAssertFalse(result.string.contains("<b>"))
        let font = attributes(of: "bold", in: result)?[.font] as? UIFont
        XCTAssertTrue(font!.fontDescriptor.symbolicTraits.contains(.traitBold))
    }

    func testMarkdownAndHtmlInlineStylesCoexist() {
        let result = render("**bold** and <i>italic</i>")
        let boldFont = attributes(of: "bold", in: result)?[.font] as? UIFont
        XCTAssertTrue(boldFont!.fontDescriptor.symbolicTraits.contains(.traitBold))
        let italicFont = attributes(of: "italic", in: result)?[.font] as? UIFont
        XCTAssertTrue(italicFont!.fontDescriptor.symbolicTraits.contains(.traitItalic))
    }

    func testHtmlAnchorProducesLinkAttribute() {
        let result = render(#"see <a href="https://example.com">site</a>"#)
        let url = attributes(of: "site", in: result)?[.link] as? URL
        XCTAssertEqual(url, URL(string: "https://example.com"))
    }

    func testHtmlDefaultStyleMatchesMarkdownStyle() {
        let style = MarkdownStyle.defaultStyle
        let result = render("<p>plain</p>", style: style)
        let attrs = attributes(of: "plain", in: result)
        XCTAssertEqual((attrs?[.font] as? UIFont)?.pointSize, style.bodyFont.pointSize)
        XCTAssertEqual(attrs?[.foregroundColor] as? UIColor, style.textColor)
    }

    func testMalformedInlineHtmlDoesNotCrash() {
        let result = render("a <span>unclosed")
        XCTAssertTrue(result.string.contains("unclosed"))
    }
}
#endif
```

并把 `MarkdownViewCoreTests.swift` 中的 `testHtmlInlineRenderedAsPlainText` 改写为新行为:

```swift
    func testHtmlInlineRenderedAsFormattedText() {
        // HTML 行内标签交给内化的 DTCoreText builder 渲染,不再原样显示标签
        let result = render("a <b>bold</b> c")
        XCTAssertFalse(result.string.contains("<b>"))
        XCTAssertTrue(result.string.contains("bold"))
    }
```

- [ ] **Step 2: 跑测试确认失败**

Run: `xcodebuild test -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:CommonMarkUITests/MarkdownViewHtmlTests 2>&1 | grep -E "error:|Executed .* failure" | tail -3`
Expected: 5 个测试失败(标签仍原样显示、无 trait)。

- [ ] **Step 3: 实现 HtmlInlineSerializer** — 新建 `Sources/CommonMarkUI/HtmlInlineSerializer.swift`:

```swift
#if canImport(UIKit)
import UIKit
import CommonMark
import CommonMarkExtGFMStrikethrough
import CommonMarkExtIns
import CommonMarkExtFootnotes
import CommonMarkExtTaskListItems
import CommonMarkExtImageAttributes

/// 把段落/标题的行内容序列化为 HTML 片段,供 HTMLAttributedStringBuilder 统一渲染。
/// markdown 行内格式映射为对应标签;HtmlInline 原样下发;扩展节点回退纯文本。
enum HtmlInlineSerializer {

    static func serialize(childrenOf parent: Node) -> String {
        var result = ""
        var child = parent.firstChild
        while let node = child {
            serialize(node, into: &result)
            child = node.next
        }
        return result
    }

    private static func serialize(_ node: Node, into output: inout String) {
        switch node {
        case let text as Text:
            output += escape(text.literal ?? "")
        case let html as HtmlInline:
            output += html.literal ?? ""
        case let strong as StrongEmphasis:
            wrap("strong", childrenOf: strong, into: &output)
        case let emphasis as Emphasis:
            wrap("em", childrenOf: emphasis, into: &output)
        case let strikethrough as Strikethrough:
            wrap("s", childrenOf: strikethrough, into: &output)
        case let ins as Ins:
            wrap("u", childrenOf: ins, into: &output)
        case let code as Code:
            output += "<code>" + escape(code.literal ?? "") + "</code>"
        case let link as Link:
            if let destination = link.destination,
                let url = AttributedStringRenderer.linkURL(from: destination)
            {
                output += "<a href=\"" + escape(url.absoluteString) + "\">"
                output += serialize(childrenOf: link)
                output += "</a>"
            } else {
                output += serialize(childrenOf: link)
            }
        case let image as Image:
            output += serialize(childrenOf: image) // alt 文本(占位语义与原生路径一致)
        case is SoftLineBreak, is HardLineBreak:
            output += "<br/>"
        case is TaskListItemMarker, is ImageAttributes:
            break // 勾选框由列表逻辑渲染;图片属性不做视觉处理
        case let reference as FootnoteReference:
            output += escape("[^\(reference.label)]")
        default:
            output += serialize(childrenOf: node)
        }
    }

    private static func wrap(_ tag: String, childrenOf node: Node, into output: inout String) {
        output += "<" + tag + ">"
        output += serialize(childrenOf: node)
        output += "</" + tag + ">"
    }

    static func escape(_ string: String) -> String {
        string
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
    }
}
#endif
```

- [ ] **Step 4: 渲染器接入** — `AttributedStringRenderer.swift` 三处修改:

**4a. 属性区之后(`footnoteDefinitions` 声明之后)追加 helper:**

```swift
    // MARK: - HTML 路径

    /// 段落到 HTMLAttributedStringBuilder 的选项:基础样式映射自 MarkdownStyle/当前属性栈。
    private func htmlOptions() -> [String: Any] {
        [
            DTDefaultFontFamily: currentFont.familyName,
            DTDefaultFontSize: Double(currentFont.pointSize),
            DTDefaultTextColor: currentAttributes[.foregroundColor] ?? style.textColor,
            DTDefaultLinkColor: style.linkColor,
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
        output.append(content)
    }

    /// 行内容含 HTML 的段落/标题:序列化为 HTML 后由 builder 构建;失败回退原生路径。
    private func renderInlineContentAsHtml(_ parent: Node) {
        let html = HtmlInlineSerializer.serialize(childrenOf: parent)
        guard let data = html.data(using: .utf8),
            let builder = HTMLAttributedStringBuilder(html: data, options: htmlOptions()),
            let rendered = builder.generatedAttributedString()
        else {
            visitChildren(parent)
            return
        }
        appendBuilderOutput(rendered)
    }
```

**4b. `visit(_ paragraph:)` 与 `visit(_ heading:)` 的子节点访问改为条件路径:**

`visit(_ paragraph:)` 中 `visitChildren(paragraph)` 改为:

```swift
        if containsHtmlInline(paragraph) {
            renderInlineContentAsHtml(paragraph)
        } else {
            visitChildren(paragraph)
        }
```

`visit(_ heading:)` 中 `visitChildren(heading)` 改为:

```swift
        if containsHtmlInline(heading) {
            renderInlineContentAsHtml(heading)
        } else {
            visitChildren(heading)
        }
```

**4c. `visit(_ htmlInline:)` 简化(理论上不再到达——段落级已拦截;保留兜底):**

保持现状 `append(htmlInline.literal ?? "")` 不变即可(兜底,例如 HtmlInline 出现在非段落容器)。

- [ ] **Step 5: 跑测试确认通过**

Run: `xcodebuild test -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:CommonMarkUITests 2>&1 | grep -E "error:|Executed|failed" | tail -4`
Expected: `Executed 33 tests, with 0 failures`(29 - 0 改写 + 5 新 = 34? 改写不增减:29 + 5 = 34 个,确认数字以实际为准)

- [ ] **Step 6: Commit**

```bash
git add Sources/CommonMarkUI Tests/CommonMarkUITests
git -c user.name="opencode" -c user.email="opencode@local" commit -m "feat(ui): render inline HTML via serialized paragraph fragments"
```

---

### Task 4: 块级 HTML 路径 + 容错回退(TDD)

**Files:**
- Modify: `Sources/CommonMarkUI/AttributedStringRenderer.swift`(`visit(_ htmlBlock:)`)
- Test: `Tests/CommonMarkUITests/MarkdownViewHtmlTests.swift`(追加)

- [ ] **Step 1: 写失败测试** — `MarkdownViewHtmlTests.swift` 追加:

```swift
    func testHtmlBlockRendersContentWithoutTags() {
        let result = render("<div><p>hello</p></div>")
        XCTAssertTrue(result.string.contains("hello"))
        XCTAssertFalse(result.string.contains("<div>"))
        XCTAssertFalse(result.string.contains("<p>"))
    }

    func testHtmlBlockUnorderedList() {
        let result = render("<ul><li>one</li><li>two</li></ul>")
        XCTAssertTrue(result.string.contains("one"))
        XCTAssertTrue(result.string.contains("two"))
        XCTAssertFalse(result.string.contains("<li>"))
    }

    func testHtmlBlockTable() {
        let result = render("<table><tr><td>a1</td><td>b1</td></tr></table>")
        XCTAssertTrue(result.string.contains("a1"))
        XCTAssertTrue(result.string.contains("b1"))
        XCTAssertFalse(result.string.contains("<td>"))
    }

    func testHtmlBlockFollowedByMarkdownParagraph() {
        let result = render("<div>block</div>\n\nafter")
        XCTAssertTrue(result.string.contains("block"))
        XCTAssertTrue(result.string.contains("after"))
        // HTML 片段与后续段落之间有换行分隔
        XCTAssertTrue(result.string.contains("block\n") || result.string.contains("block\n\n"))
    }
```

- [ ] **Step 2: 跑测试确认失败**

Run: `xcodebuild test -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:CommonMarkUITests/MarkdownViewHtmlTests 2>&1 | grep -E "error:|Executed .* failure" | tail -3`
Expected: 4 个新测试失败(块级 HTML 仍按纯文本原样显示)。

- [ ] **Step 3: 实现** — `visit(_ htmlBlock:)` 全量替换为:

```swift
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
```

- [ ] **Step 4: 跑测试确认通过**

Run: `xcodebuild test -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:CommonMarkUITests 2>&1 | grep -E "error:|Executed|failed" | tail -4`
Expected: `Executed 38 tests, with 0 failures`(以实际为准)

- [ ] **Step 5: Commit**

```bash
git add Sources/CommonMarkUI Tests/CommonMarkUITests
git -c user.name="opencode" -c user.email="opencode@local" commit -m "feat(ui): render block-level HTML with graceful text fallback"
```

---

### Task 5: Demo 示例 + 全量验证 + 收尾

**Files:**
- Modify: `Demo/MarkdownDemo/Sources/Examples.swift`

- [ ] **Step 1: Examples.swift 在 `("混合长文", ...)` 之前插入两个示例:**

```swift
        ("HTML 行内", """
        行内混排:**markdown 粗体** 与 <b>HTML 粗体</b>、<i>斜体</i>、<u>下划线</u>。

        带 <a href="https://example.com">HTML 链接</a> 与 [markdown 链接](https://example.com)。

        <font color="red">红色文字</font> 与 <code>inline code</code>。
        """),
        ("HTML 块级", """
        <div>
        <h3>HTML 标题</h3>
        <p>这是一个 <b>div</b> 容器,内含列表与表格:</p>
        <ul>
        <li>第一项</li>
        <li>第二项</li>
        </ul>
        <table border="1">
        <tr><th>名称</th><th>数量</th></tr>
        <tr><td>苹果</td><td>3</td></tr>
        <tr><td>香蕉</td><td>5</td></tr>
        </table>
        </div>

        后续 markdown 段落**正常**渲染。
        """),
```

- [ ] **Step 2: Demo 构建+安装运行**

```bash
xcodebuild -project Demo/MarkdownDemo/MarkdownDemo.xcodeproj -scheme MarkdownDemo -destination 'platform=iOS Simulator,name=iPhone 17' build 2>&1 | tail -1
APP=$(ls -d ~/Library/Developer/Xcode/DerivedData/MarkdownDemo-*/Build/Products/Debug-iphonesimulator/MarkdownDemo.app)
xcrun simctl install booted "$APP" && xcrun simctl launch booted com.commonmarkswift.MarkdownDemo
sleep 3 && xcrun simctl spawn booted launchctl list | grep -c MarkdownDemo
```

Expected: `BUILD SUCCEEDED`;grep 计数 `1`(进程存活未崩)。

- [ ] **Step 3: 全量验证**

```bash
swift build 2>&1 | tail -1
swift test 2>&1 | grep -cE "error:|failed"
xcodebuild test -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17' 2>&1 | grep -E "TEST (SUCCEEDED|FAILED)" | tail -1
```

Expected: `Build complete!`;`0`;`TEST SUCCEEDED`。

- [ ] **Step 4: spec 对照 + .gitignore**

逐条核对 spec 工程改动清单 1–10;`.gitignore` 追加 `DTCoreText/`:

```
DTCoreText/
```

- [ ] **Step 5: Commit**

```bash
git add Demo .gitignore
git -c user.name="opencode" -c user.email="opencode@local" commit -m "feat(demo): add HTML rendering examples; ignore DTCoreText reference checkout"
```

---

## Self-Review 记录(计划作者已完成)

- **Spec 覆盖**:清单 1→Task 1 Step 2/6;2→Task 1 Step 1;3→Task 1 Step 1;4→Task 2;5→Tasks 3–4;6→Task 1 Step 6/7;7→Tasks 3–4;8→Task 1 Step 4;9→Task 5 Step 4;10→Task 5 Step 1。行为约定(样式映射/链接回调/容错/间距)分别落于 Task 3 Step 4a、Task 3 测试、Task 4 Step 3。测试六点全覆盖;`testHtmlInlineRenderedAsPlainText` 改写于 Task 3 Step 1。
- **Placeholder 扫描**:Task 2 Step 3 为编译驱动收敛,给出确切候选清单、转换脚本、决策规则与完成判定(BUILD SUCCEEDED + 29 测试绿),非占位;其余步骤均含完整代码/命令。
- **类型一致性**:`HtmlInlineSerializer.serialize(childrenOf:)`/`escape(_:)`、`htmlOptions()`、`containsHtmlInline(_:)`、`appendBuilderOutput(_:)`、`renderInlineContentAsHtml(_:)`、`linkURL(from:)`(既有,static)签名前后一致;`DTDefaultFontFamily/Size/TextColor/LinkColor` 为内化文件 DTCoreTextConstants.swift 中的 String 常量;`HTMLParser`/`HTMLParserEvent` 为 Task 1 内化的 public 类型。
