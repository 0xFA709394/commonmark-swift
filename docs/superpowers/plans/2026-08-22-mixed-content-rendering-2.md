# Markdown 内嵌 HTML 混排渲染强化(第二轮)实现计划

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 按 `docs/superpowers/specs/2026-08-22-mixed-content-rendering-2-design.md` 修复表格单元格内联 HTML 渲染 + 混排段落脚注引用上标化,并在 demo 增加混排测试用例。

**Architecture:** 两处独立修复:(a) `renderInlineFragment` 加 `containsHtmlInline` 门控走 HTML 路径;(b) `HtmlInlineSerializer` 加 `footnoteNumbers` 贯通,`FootnoteReference` → `<sup>[^N]</sup>`。

**Tech Stack:** Swift 5.9、UIKit、XCTest(demo target,CocoaPods 单体 `CommonMark` 模块,iPhone 17 Pro 模拟器)。

## 仓库关键事实(执行时不要重新探索)

- `AttributedStringRenderer.swift`:`renderInlineFragment(_:)`(约 377-391,交换 output/stack 后 `visitChildren(parent)`);`renderInlineContentAsHtml(_:)`(138-148,调 `HtmlInlineSerializer.serialize(childrenOf: parent)`);`footnoteNumbers: [String: Int]`(33 行,由 `collectFootnotes` 预扫描填充);`containsHtmlInline(_:)`(117-125)。
- `HtmlInlineSerializer.swift`:`serialize(childrenOf:)`(16-24)、`serialize(_:into:)`(26-65,`FootnoteReference` 分支 60-61)、`wrap(_:childrenOf:into:)`(67-71)。
- demo 测试模式:参考 `MixedContentRenderTests.swift`(既有,`render`/`attachments`/`traits` helper)。
- 表格 cell:`tableModel(for:)` 经 `renderInlineFragment` 产 `NSAttributedString`(MarkdownTableModel.header/rows)。
- 测试命令:`xcodebuild test -workspace MarkdownUIDemo/MarkdownUIDemo.xcworkspace -scheme MarkdownUIDemo -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -only-testing:MarkdownUIDemoTests/MixedContentRenderTests 2>&1 | grep -E "error:|Executed|failed" | tail -3`
- 提交:`git -c user.name="opencode" -c user.email="opencode@local" commit -m "..."`

---

### Task 1: 表格 cell 内联 HTML(TDD)

**Files:**
- Modify: `Sources/CommonMarkUI/AttributedStringRenderer.swift`(`renderInlineFragment`)
- Test: `MarkdownUIDemo/MarkdownUIDemoTests/MixedContentRenderTests.swift`(追加)

- [ ] **Step 1: 写失败测试** — `MixedContentRenderTests.swift` 追加:

```swift
    /// 表格单元格内联 HTML 应渲染(加粗),而非字面显示标签。
    func testTableCellInlineHtmlRenders() {
        let view = MarkdownView(frame: CGRect(x: 0, y: 0, width: 390, height: 800), textContainer: nil)
        view.markdown = "| a <b>bold</b> | c |\n|---|---|\n| 1 | 2 |"
        var headerCell: NSAttributedString?
        for content in view.embeddedContents {
            if case .table(let model) = content.kind { headerCell = model.header.first }
        }
        guard let cell = headerCell else { XCTFail("无表格"); return }
        XCTAssertFalse(cell.string.contains("<b>"), "cell 不应字面显示 HTML 标签")
        var hasBold = false
        cell.enumerateAttribute(.font, in: NSRange(location: 0, length: cell.length)) { value, range, _ in
            let sub = (cell.string as NSString).substring(with: range)
            if sub == "bold", let f = value as? UIFont,
                f.fontDescriptor.symbolicTraits.contains(.traitBold) {
                hasBold = true
            }
        }
        XCTAssertTrue(hasBold, "cell 内 <b> 应渲染为加粗")
    }
```

- [ ] **Step 2: 跑测试确认失败**

Run: `xcodebuild test -workspace MarkdownUIDemo/MarkdownUIDemo.xcworkspace -scheme MarkdownUIDemo -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -only-testing:MarkdownUIDemoTests/MixedContentRenderTests/testTableCellInlineHtmlRenders 2>&1 | grep -E "error:|Executed|failed" | tail -3`
Expected: 失败(cell 字面含 `<b>`,无加粗 run)。

- [ ] **Step 3: 实现** — `renderInlineFragment(_:)` 把 `visitChildren(parent)` 改为条件路径:

```swift
        isRenderingFragment = true
        if containsHtmlInline(parent) {
            renderInlineContentAsHtml(parent)
        } else {
            visitChildren(parent)
        }
        isRenderingFragment = false
```

(完整上下文:`isRenderingFragment = true` 与 `= false` 之间。)

- [ ] **Step 4: 跑测试确认通过**

Run: `xcodebuild test -workspace MarkdownUIDemo/MarkdownUIDemo.xcworkspace -scheme MarkdownUIDemo -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -only-testing:MarkdownUIDemoTests/MixedContentRenderTests 2>&1 | grep -E "error:|Executed|failed" | tail -3`
Expected: `Executed 6 tests, with 0 failures`。

- [ ] **Step 5: 提交**

```bash
git add Sources/CommonMarkUI/AttributedStringRenderer.swift MarkdownUIDemo/MarkdownUIDemoTests/MixedContentRenderTests.swift
git -c user.name="opencode" -c user.email="opencode@local" commit -m "feat(ui): render inline HTML inside table cells"
```

---

### Task 2: 脚注引用混排上标化(TDD)

**Files:**
- Modify: `Sources/CommonMarkUI/HtmlInlineSerializer.swift`
- Modify: `Sources/CommonMarkUI/AttributedStringRenderer.swift`(`renderInlineContentAsHtml` 传参)
- Test: `MarkdownUIDemo/MarkdownUIDemoTests/MixedContentRenderTests.swift`(追加)

- [ ] **Step 1: 写失败测试** — `MixedContentRenderTests.swift` 追加:

```swift
    /// 混排段落脚注引用应上标化(字号小于正文),非全号字面。
    func testFootnoteReferenceSuperscriptInMixedParagraph() {
        let s = render("text[^1] and <b>bold</b>\n\n[^1]: note")
        let range = (s.string as NSString).range(of: "[^1]")
        XCTAssertNotEqual(range.location, NSNotFound, "脚注引用应渲染")
        let font = s.attribute(.font, at: range.location, effectiveRange: nil) as? UIFont
        let bodyFont = MarkdownStyle.defaultStyle.bodyFont
        XCTAssertNotNil(font)
        XCTAssertLessThan(font!.pointSize, bodyFont.pointSize, "脚注引用应上标小号(字号 < 正文)")
    }
```

- [ ] **Step 2: 跑测试确认失败**

Run: `xcodebuild test -workspace MarkdownUIDemo/MarkdownUIDemo.xcworkspace -scheme MarkdownUIDemo -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -only-testing:MarkdownUIDemoTests/MixedContentRenderTests/testFootnoteReferenceSuperscriptInMixedParagraph 2>&1 | grep -E "error:|Executed|failed" | tail -3`
Expected: 失败(引用为全号字面,字号不小于正文)。

- [ ] **Step 3: 实现**

**(a) `HtmlInlineSerializer.swift`:**

`serialize(childrenOf:)` 签名加参数:

```swift
    static func serialize(childrenOf parent: Node, footnoteNumbers: [String: Int] = [:]) -> String {
        var result = ""
        var child = parent.firstChild
        while let node = child {
            serialize(node, footnoteNumbers: footnoteNumbers, into: &result)
            child = node.next
        }
        return result
    }
```

`serialize(_:into:)` 签名加 `footnoteNumbers: [String: Int]`,递归调用全部贯通(含 `wrap`);`FootnoteReference` 分支(60-61 行)改为:

```swift
        case let reference as FootnoteReference:
            if let number = footnoteNumbers[reference.label] {
                output += "<sup>[^\(number)]</sup>"
            } else {
                output += escape("[^\(reference.label)]")
            }
```

`wrap` 与 `serialize` 内的递归调用(`serialize(childrenOf:)` 各处)改为传 `footnoteNumbers`。

**(b) `AttributedStringRenderer.swift` 的 `renderInlineContentAsHtml`**:

```swift
        let html = HtmlInlineSerializer.serialize(childrenOf: parent, footnoteNumbers: footnoteNumbers)
```

- [ ] **Step 4: 跑测试确认通过**

Run: `xcodebuild test -workspace MarkdownUIDemo/MarkdownUIDemo.xcworkspace -scheme MarkdownUIDemo -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -only-testing:MarkdownUIDemoTests/MixedContentRenderTests 2>&1 | grep -E "error:|Executed|failed" | tail -3`
Expected: `Executed 7 tests, with 0 failures`。

- [ ] **Step 5: 提交**

```bash
git add Sources/CommonMarkUI/HtmlInlineSerializer.swift Sources/CommonMarkUI/AttributedStringRenderer.swift MarkdownUIDemo/MarkdownUIDemoTests/MixedContentRenderTests.swift
git -c user.name="opencode" -c user.email="opencode@local" commit -m "feat(ui): superscript footnote references in mixed HTML paragraphs"
```

---

### Task 3: 全量回归

- [ ] **Step 1: macOS** — `swift test 2>&1 | grep -cE "error:|failed"` → `0`
- [ ] **Step 2: iOS 库** — `xcodebuild test -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17 Pro' 2>&1 | grep -E "Executed|TEST (SUCCEEDED|FAILED)" | tail -3` → `Executed 103 tests, with 0 failures`。
- [ ] **Step 3: demo** — `xcodebuild test -workspace MarkdownUIDemo/MarkdownUIDemo.xcworkspace -scheme MarkdownUIDemo -destination 'platform=iOS Simulator,name=iPhone 17 Pro' 2>&1 | grep -E "Executed|TEST (SUCCEEDED|FAILED)" | tail -3` → `Executed 25 tests, with 0 failures`(23 + 2 新)。

---

## Self-Review 记录(计划作者已完成)

- **Spec 覆盖**:表格 cell HTML 门控→Task 1;脚注上标化(序列化器参数贯通 + `<sup>`)→Task 2;测试两点→各 Task Step 1;回归→Task 3。非目标(脚注定义位置/块级 HTML/原生图片路径)未纳入。
- **Placeholder 扫描**:所有步骤含完整代码/命令,无 TBD。
- **类型一致性**:`serialize(childrenOf:footnoteNumbers:)`/`serialize(_:footnoteNumbers:into:)`/`wrap(_:childrenOf:footnoteNumbers:into:)` 签名贯通一致;`footnoteNumbers[label]` 为 `Int?`;`renderInlineContentAsHtml` 传 `footnoteNumbers`(self 属性)。
