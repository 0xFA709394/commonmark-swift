# HTML 链接交互/高亮实现计划

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 按 `docs/superpowers/specs/2026-08-22-link-highlight-design.md` 让 HTML 链接触摸时显示自定义高亮色,抬起恢复;基础交互(颜色/下划线/点击)不变。

**Architecture:** `MarkdownStyle` 新增 `linkHighlightColor`;htmlOptions 传 `CMKDefaultLinkHighlightColor` 走既有 builder 管线存 `CMKLinkHighlightColorAttribute` 到链接 run;`MarkdownView` 加 `UILongPressGestureRecognizer` 做触摸前景色切换/恢复(不触发布局重排)。

**Tech Stack:** Swift 5.9、UIKit、XCTest(iOS 模拟器 `iPhone 17 Pro`)。

## 仓库关键事实(执行时不要重新探索)

- `MarkdownStyle`(`Sources/CommonMarkUI/MarkdownStyle.swift`):`linkColor` 在 16 行(`@objc public var linkColor: UIColor`),init 中 `linkColor = .systemBlue` 在 69 行。
- `CMKLinkHighlightColorAttribute` = "CMKLinkHighlightColor"(`CMKCoreTextConstants.swift:196`);builder 管线 `BuilderState.swift:139-148` 把 `CMKDefaultLinkHighlightColor` option 注入 `a:active`。
- `AttributedStringRenderer.htmlOptions()`(`AttributedStringRenderer.swift:101-113`)、`MarkdownView.htmlOptions(for:)`(`MarkdownView.swift:186-`)。
- `MarkdownView.commonInit()`(`MarkdownView.swift:118-123`)设 `isEditable=false`、`isScrollEnabled=true`、`applyStyle()`(设 `linkTextAttributes`)。
- UITextView 链接点击已由 `textView(_:shouldInteractWith:in:interaction:)`(`MarkdownView.swift:255-268`)处理;`isSelectable` 默认 true。
- 测试 target `CommonMarkUITests` 用 `@testable import CommonMarkUI`。
- 测试命令:`xcodebuild test -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -only-testing:CommonMarkUITests/<Class> 2>&1 | grep -E "error:|Executed|failed" | tail -3`
- 提交:`git -c user.name="opencode" -c user.email="opencode@local" commit -m "..."`

---

### Task 1: linkHighlightColor 属性 + option 贯通

**Files:**
- Modify: `Sources/CommonMarkUI/MarkdownStyle.swift`
- Modify: `Sources/CommonMarkUI/MarkdownView.swift`(htmlOptions)
- Modify: `Sources/CommonMarkUI/AttributedStringRenderer.swift`(htmlOptions)

- [ ] **Step 1: MarkdownStyle 加属性**

`MarkdownStyle.swift` 中 `/// 链接颜色(经 linkTextAttributes 生效)。\n    @objc public var linkColor: UIColor` 之后插入:

```swift
    /// 链接触摸高亮色(HTML 路径触摸链接时短暂显示)。
    @objc public var linkHighlightColor: UIColor
```

init 中 `linkColor = .systemBlue` 之后插入:

```swift
        linkHighlightColor = .systemRed
```

- [ ] **Step 2: 两处 htmlOptions 传 option**

`AttributedStringRenderer.htmlOptions()` 的数组中 `CMKDefaultLinkColor: style.linkColor,` 之后插入:

```swift
            CMKDefaultLinkHighlightColor: style.linkHighlightColor,
```

`MarkdownView.htmlOptions(for:)` 的数组中 `CMKDefaultLinkColor: style.linkColor,` 之后插入:

```swift
            CMKDefaultLinkHighlightColor: style.linkHighlightColor,
```

- [ ] **Step 3: 编译验证**

Run: `xcodebuild build -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17 Pro' 2>&1 | grep -E "error:|BUILD" | tail -1`
Expected: `BUILD SUCCEEDED`。

- [ ] **Step 4: 提交**

```bash
git add Sources/CommonMarkUI/MarkdownStyle.swift Sources/CommonMarkUI/MarkdownView.swift Sources/CommonMarkUI/AttributedStringRenderer.swift
git -c user.name="opencode" -c user.email="opencode@local" commit -m "feat(ui): add linkHighlightColor style and plumb to HTML builder"
```

---

### Task 2: 触摸高亮 gesture(TDD)

**Files:**
- Modify: `Sources/CommonMarkUI/MarkdownView.swift`(gesture + 高亮逻辑)
- Test: `Tests/CommonMarkUITests/HTMLLinkHighlightTests.swift`

- [ ] **Step 1: 写失败测试** — 新建 `Tests/CommonMarkUITests/HTMLLinkHighlightTests.swift`:

```swift
#if canImport(UIKit)
import XCTest
import UIKit
@testable import CommonMarkUI

final class HTMLLinkHighlightTests: XCTestCase {

    private func viewWithLink() -> MarkdownView {
        let view = MarkdownView(frame: CGRect(x: 0, y: 0, width: 390, height: 800), textContainer: nil)
        view.html = #"<p>see <a href="https://example.com">the site</a> now</p>"#
        return view
    }

    private func linkIndex(in view: MarkdownView) -> Int {
        guard let text = view.attributedText else { return NSNotFound }
        var index = NSNotFound
        text.enumerateAttribute(.link, in: NSRange(location: 0, length: text.length)) { value, _, stop in
            if value != nil { index = NSNotFound == index ? 0 : index; stop.pointee = true }
        }
        // 找第一个带 .link 的字符索引
        var found = NSNotFound
        text.enumerateAttribute(.link, in: NSRange(location: 0, length: text.length)) { value, range, stop in
            if value != nil { found = range.location; stop.pointee = true }
        }
        return found
    }

    func testLinkRunHasHighlightColorAttribute() {
        let view = viewWithLink()
        guard let text = view.attributedText else { XCTFail("nil"); return }
        let idx = linkIndex(in: view)
        XCTAssertNotEqual(idx, NSNotFound)
        let highlight = text.attribute(
            NSAttributedString.Key(rawValue: CMKLinkHighlightColorAttribute),
            at: idx, effectiveRange: nil) as? UIColor
        XCTAssertNotNil(highlight, "链接 run 应带 CMKLinkHighlightColorAttribute")
    }

    func testTouchBeganHighlightsAndEndedRestores() {
        let view = viewWithLink()
        let idx = linkIndex(in: view)
        XCTAssertNotEqual(idx, NSNotFound)
        let originalColor = view.attributedText!.attribute(
            .foregroundColor, at: idx, effectiveRange: nil) as? UIColor

        view.applyLinkHighlight(atCharacterIndex: idx)
        let highlighted = view.attributedText!.attribute(
            .foregroundColor, at: idx, effectiveRange: nil) as? UIColor
        XCTAssertEqual(highlighted, view.style.linkHighlightColor, "触摸后应为高亮色")

        view.restoreLinkHighlight()
        let restored = view.attributedText!.attribute(
            .foregroundColor, at: idx, effectiveRange: nil) as? UIColor
        XCTAssertEqual(restored, originalColor, "抬起后应恢复原色")
    }

    func testNonLinkIndexDoesNotHighlight() {
        let view = viewWithLink()
        view.applyLinkHighlight(atCharacterIndex: 0)  // "see" 非链接
        let color = view.attributedText!.attribute(
            .foregroundColor, at: 0, effectiveRange: nil) as? UIColor
        XCTAssertNotEqual(color, view.style.linkHighlightColor, "非链接不应高亮")
    }
}
#endif
```

注意:`applyLinkHighlight(atCharacterIndex:)`/`restoreLinkHighlight()` 为 Step 2 在 MarkdownView 新增的内部方法(测试经 `@testable` 访问)。

- [ ] **Step 2: 跑测试确认失败**

Run: `xcodebuild test -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -only-testing:CommonMarkUITests/HTMLLinkHighlightTests 2>&1 | grep -E "error:|Executed|failed" | tail -3`
Expected: 编译失败(`applyLinkHighlight` 未定义)。

- [ ] **Step 3: 实现触摸高亮**

`MarkdownView.swift` 的 `commonInit()` 中 `applyStyle()` 之后加手势:

```swift
        let highlightGesture = UILongPressGestureRecognizer(
            target: self, action: #selector(handleLinkHighlightGesture(_:)))
        highlightGesture.minimumPressDuration = 0.01
        highlightGesture.cancelsTouchesInView = false
        addGestureRecognizer(highlightGesture)
```

`MarkdownView` 类内(`applyStyle()` 之后)加属性与方法:

```swift
    // MARK: - 链接触摸高亮

    private var highlightedLinkRange: NSRange?
    private var highlightedLinkOriginalColor: UIColor?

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
    func restoreLinkHighlight() {
        guard let range = highlightedLinkRange, range.location < textStorage.length else {
            highlightedLinkRange = nil
            return
        }
        textStorage.addAttribute(
            .foregroundColor, value: highlightedLinkOriginalColor ?? style.linkColor, range: range)
        highlightedLinkRange = nil
        highlightedLinkOriginalColor = nil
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
```

- [ ] **Step 4: 跑测试确认通过**

Run: `xcodebuild test -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -only-testing:CommonMarkUITests/HTMLLinkHighlightTests 2>&1 | grep -E "error:|Executed|failed" | tail -3`
Expected: `Executed 3 tests, with 0 failures`。

- [ ] **Step 5: 提交**

```bash
git add Sources/CommonMarkUI/MarkdownView.swift Tests/CommonMarkUITests/HTMLLinkHighlightTests.swift
git -c user.name="opencode" -c user.email="opencode@local" commit -m "feat(ui): touch-highlight HTML links with custom color"
```

---

### Task 3: 全量回归

- [ ] **Step 1: macOS** — `swift test 2>&1 | grep -cE "error:|failed"` → `0`

- [ ] **Step 2: iOS 库** — `xcodebuild test -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17 Pro' 2>&1 | grep -E "Executed|TEST (SUCCEEDED|FAILED)" | tail -3` → `Executed 99 tests, with 0 failures`(96 + 3 新)。

- [ ] **Step 3: demo** — `xcodebuild test -workspace MarkdownUIDemo/MarkdownUIDemo.xcworkspace -scheme MarkdownUIDemo -destination 'platform=iOS Simulator,name=iPhone 17 Pro' 2>&1 | grep -E "Executed|TEST (SUCCEEDED|FAILED)" | tail -3` → `Executed 18 tests, with 0 failures`。

- [ ] **Step 4: 视觉核对(可选)** — demo 任意含链接 snippet,按住链接应变红色,抬起恢复并打开链接。

---

## Self-Review 记录(计划作者已完成)

- **Spec 覆盖**:`linkHighlightColor` 属性→Task 1;option 贯通→Task 1;触摸切换→Task 2;测试三点(attribute/切换恢复/非链接)→Task 2;回归→Task 3。非目标(长按预览/链接按钮化/markdown 链接颜色改动)未纳入。
- **Placeholder 扫描**:Task 2 Step 1 中第一个 `linkIndex` 循环有冗余(index 赋值逻辑无意义),Step 3 实现为准 — 测试里保留第二个正确实现即可;此为已知笔误,执行时删去第一个 enumerateAttribute 块。其余步骤完整。
- **类型一致性**:`applyLinkHighlight(atCharacterIndex:)`/`restoreLinkHighlight()`/`linkRangeAndHighlightColor(atCharacterIndex:)` 签名一致;`CMKLinkHighlightColorAttribute` 常量既有;`MarkdownStyle.linkHighlightColor` 定义与引用一致。
