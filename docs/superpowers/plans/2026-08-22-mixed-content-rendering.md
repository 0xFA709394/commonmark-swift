# Markdown 内嵌 HTML 混排渲染强化实现计划

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 按 `docs/superpowers/specs/2026-08-22-mixed-content-rendering-design.md` 让混排段落的 markdown 图片保留为真实图片(不再退化为 alt 文本),并在 demo 增加混排渲染测试用例。

**Architecture:** `HtmlInlineSerializer` 的 `Image` 分支改为输出 `<img src [width height]>`(复用 `AttributedStringRenderer.imageModel(for:)`),混排段落图片经内化 builder 转为 `ImageTextAttachment`(#1 占位 + #2 远程加载)。

**Tech Stack:** Swift 5.9、UIKit、XCTest(iOS 模拟器 `iPhone 17 Pro`,demo 用 CocoaPods 单体 `CommonMark` 模块)。

## 仓库关键事实(执行时不要重新探索)

- `HtmlInlineSerializer.swift`(`Sources/CommonMarkUI/HtmlInlineSerializer.swift`):`Image` 分支在 52-53 行(`serialize(childrenOf: image)` = alt 文本);`ImageAttributes` 分支在 58-59 行(`break`);`escape()`(73-79);文件包裹 `#if canImport(UIKit)` + `#if !COCOAPODS` import。
- `AttributedStringRenderer.imageModel(for:)`(`AttributedStringRenderer.swift:410`):`static func`,internal,同模块,返回 `MarkdownImageModel`(`let url: URL?`、`let altText: String`、`let width: NSNumber?`、`let height: NSNumber?`,EmbeddedContent.swift:42-49)。
- 测试 target `MarkdownUIDemoTests`(demo,CocoaPods):`import CommonMark`(单体),模式 = `MarkdownView` + `view.markdown = ...` + `view.attributedText` + `enumerateAttribute`。参考 `MarkdownViewHtmlTests.swift`。
- demo 测试命令:`xcodebuild test -workspace MarkdownUIDemo/MarkdownUIDemo.xcworkspace -scheme MarkdownUIDemo -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -only-testing:MarkdownUIDemoTests/<Class> 2>&1 | grep -E "error:|Executed|failed" | tail -3`
- 提交:`git -c user.name="opencode" -c user.email="opencode@local" commit -m "..."`

---

### Task 1: 图片保留修复(TDD)

**Files:**
- Modify: `Sources/CommonMarkUI/HtmlInlineSerializer.swift`
- Test: `MarkdownUIDemo/MarkdownUIDemoTests/MixedContentRenderTests.swift`

- [ ] **Step 1: 写失败测试** — 新建 `MarkdownUIDemo/MarkdownUIDemoTests/MixedContentRenderTests.swift`:

```swift
import XCTest
import UIKit
import CommonMark

/// markdown + HTML 混排渲染测试:图片保留、链接图、带尺寸图、嵌套强调、code 字面量等。
final class MixedContentRenderTests: XCTestCase {

    private func render(_ markdown: String) -> NSAttributedString {
        let view = MarkdownView(frame: CGRect(x: 0, y: 0, width: 390, height: 800), textContainer: nil)
        view.markdown = markdown
        return view.attributedText
    }

    private func attachments(in string: NSAttributedString) -> [NSTextAttachment] {
        var result: [NSTextAttachment] = []
        string.enumerateAttribute(.attachment, in: NSRange(location: 0, length: string.length)) { value, _, _ in
            if let att = value as? NSTextAttachment { result.append(att) }
        }
        return result
    }

    private func traits(of substring: String, in string: NSAttributedString) -> UIFontDescriptor.SymbolicTraits? {
        let range = (string.string as NSString).range(of: substring)
        guard range.location != NSNotFound else { return nil }
        return (string.attribute(.font, at: range.location, effectiveRange: nil) as? UIFont)?
            .fontDescriptor.symbolicTraits
    }

    /// 图片在混排段落保留为附件(带尺寸)。
    func testMixedParagraphImagePreservedWithSize() {
        let s = render("![alt](https://example.com/a.png){width=100 height=50} and <b>bold</b>")
        let atts = attachments(in: s)
        XCTAssertFalse(atts.isEmpty, "混排段落图片应保留为附件,不应退化为 alt 文本")
        let bounds = atts.first?.attachmentBounds(
            for: nil, proposedLineFragment: .zero, glyphPosition: .zero, characterIndex: 0)
        XCTAssertEqual(bounds?.size, CGSize(width: 100, height: 50))
    }

    /// 链接图:图片保留且带链接。
    func testLinkedImagePreservesLink() {
        let s = render("[![alt](https://example.com/a.png)](https://example.com) <b>x</b>")
        let atts = attachments(in: s)
        XCTAssertFalse(atts.isEmpty)
        var linkOnImage = false
        s.enumerateAttribute(.link, in: NSRange(location: 0, length: s.length)) { value, range, _ in
            if value != nil, s.attribute(.attachment, at: range.location, effectiveRange: nil) != nil {
                linkOnImage = true
            }
        }
        XCTAssertTrue(linkOnImage, "链接图的附件 run 应带 .link")
    }

    /// 无 URL 图片退化为 alt 文本。
    func testImageWithoutURLFallsBackToAltText() {
        let s = render("![just alt]() <b>x</b>")
        XCTAssertTrue(s.string.contains("just alt"))
        XCTAssertTrue(attachments(in: s).isEmpty, "无 URL 图片应退化为 alt 文本")
    }

    /// 嵌套强调含 HTML 全段加粗。
    func testNestedEmphasisWithHtmlAllBold() {
        let s = render("**bold <b>html</b> end**")
        XCTAssertEqual(traits(of: "bold html end", in: s)?.contains(.traitBold), true)
    }

    /// code 内 HTML 标签按字面等宽显示(不解析为 HTML)。
    func testCodeSpanShowsHtmlTagsLiterally() {
        let s = render("code `<b>not bold</b>` end")
        XCTAssertTrue(s.string.contains("<b>not bold</b>"))
        let traits = traits(of: "<b>not bold</b>", in: s)
        XCTAssertFalse(traits?.contains(.traitBold) ?? false, "code 内标签不应加粗")
    }
}
```

- [ ] **Step 2: 跑测试确认失败**

Run: `xcodebuild test -workspace MarkdownUIDemo/MarkdownUIDemo.xcworkspace -scheme MarkdownUIDemo -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -only-testing:MarkdownUIDemoTests/MixedContentRenderTests 2>&1 | grep -E "error:|Executed|failed" | tail -3`
Expected: `testMixedParagraphImagePreservedWithSize` / `testLinkedImagePreservesLink` 失败(图片退化为 alt,无附件);其余通过。

- [ ] **Step 3: 实现** — `HtmlInlineSerializer.swift` 的 `Image` 分支(52-53 行):

把:

```swift
        case let image as Image:
            output += serialize(childrenOf: image) // alt 文本(与表格等行内片段的退化行为一致)
```

改为:

```swift
        case let image as Image:
            let model = AttributedStringRenderer.imageModel(for: image)
            if let url = model.url {
                var tag = "<img src=\"" + escape(url.absoluteString) + "\""
                if let width = model.width { tag += " width=\"\(width.intValue)\"" }
                if let height = model.height { tag += " height=\"\(height.intValue)\"" }
                tag += ">"
                output += tag
            } else {
                output += serialize(childrenOf: image) // 无 URL 退化 alt 文本
            }
```

(`ImageAttributes` 分支保持 `break`:尺寸已吸收进 img 标签。)

- [ ] **Step 4: 跑测试确认通过**

Run: `xcodebuild test -workspace MarkdownUIDemo/MarkdownUIDemo.xcworkspace -scheme MarkdownUIDemo -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -only-testing:MarkdownUIDemoTests/MixedContentRenderTests 2>&1 | grep -E "error:|Executed|failed" | tail -3`
Expected: `Executed 5 tests, with 0 failures`。

- [ ] **Step 5: 提交**

```bash
git add Sources/CommonMarkUI/HtmlInlineSerializer.swift MarkdownUIDemo/MarkdownUIDemoTests/MixedContentRenderTests.swift
git -c user.name="opencode" -c user.email="opencode@local" commit -m "feat(ui): preserve markdown images in mixed HTML paragraphs"
```

---

### Task 2: 全量回归

- [ ] **Step 1: macOS** — `swift test 2>&1 | grep -cE "error:|failed"` → `0`
- [ ] **Step 2: iOS 库** — `xcodebuild test -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17 Pro' 2>&1 | grep -E "Executed|TEST (SUCCEEDED|FAILED)" | tail -3` → `Executed 103 tests, with 0 failures`(库测试不变)。
- [ ] **Step 3: demo** — `xcodebuild test -workspace MarkdownUIDemo/MarkdownUIDemo.xcworkspace -scheme MarkdownUIDemo -destination 'platform=iOS Simulator,name=iPhone 17 Pro' 2>&1 | grep -E "Executed|TEST (SUCCEEDED|FAILED)" | tail -3` → `Executed 23 tests, with 0 failures`(18 + 5 新)。

---

## Self-Review 记录(计划作者已完成)

- **Spec 覆盖**:`Image` 分支改 `<img>`→Task 1 Step 3;测试五点(带尺寸图/链接图/无 URL 退化/嵌套强调/code 字面量)→Step 1;回归→Task 2。非目标(脚注上标、markdown 原生图片路径、块内 markdown、XCUITest)未纳入。
- **Placeholder 扫描**:所有步骤含完整代码/命令,无 TBD。
- **类型一致性**:`imageModel(for:)` internal static 签名与使用一致;`model.url/.width/.height`(URL?/NSNumber?)使用一致;`escape(_:)` 既有 static。
