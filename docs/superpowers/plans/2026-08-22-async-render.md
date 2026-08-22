# HTML/markdown 大文档异步渲染实现计划

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 按 `docs/superpowers/specs/2026-08-22-async-render-design.md` 给 `MarkdownView` 加 opt-in 异步渲染(`rendersAsynchronously`),大文档后台构建、主线程应用,默认同步行为不变。

**Architecture:** `MarkdownView` 新增 `rendersAsynchronously: Bool`(默认 false)+ `renderGeneration` 代际守卫;`renderHtml()`/`renderMarkdown()` 在开启时走 `Task.detached` 后台构建 + `MainActor.run` 主线程应用。

**Tech Stack:** Swift 5.9、UIKit、Swift Concurrency、XCTest(iOS 模拟器 `iPhone 17 Pro`)。

## 仓库关键事实(执行时不要重新探索)

- `MarkdownView`(`Sources/CommonMarkUI/MarkdownView.swift`):
  - `renderActiveContent()`(140-145)switch 调 `renderMarkdown()`/`renderHtml()`。
  - `renderMarkdown()`(147-158):parse → `AttributedStringRenderer(...).renderResult` → `attributedText = result.string` → `embeddedContents = result.embeddedContents` → `embeddedViewManager.install(contents:in:)`。
  - `renderHtml()`(约 167-191):设 `options`(含 `CMKMaxImageSize`)→ sync `builder.generatedAttributedString()` → `final`(link inject)→ `attributedText = final` → `HTMLRemoteImageLoader.loadRemoteImages`;失败回退纯文本。
  - `layoutSubviews()`(130-138):markdown 宽度变化时直接调 `renderMarkdown()`。
  - `imageLoader`(89 行)、`effectiveContentWidth()`(161-164)、`Self.parser`(静态)。
- builder async 版本:`HTMLAttributedStringBuilder.generatedAttributedString() async -> NSAttributedString?`(`HTMLAttributedStringBuilder.swift:88`)。
- 测试 target `CommonMarkUITests` 用 `@testable import CommonMarkUI`;`view.attributedText` 为 `NSAttributedString?`。
- 测试命令:`xcodebuild test -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -only-testing:CommonMarkUITests/<Class> 2>&1 | grep -E "error:|Executed|failed" | tail -3`
- 提交:`git -c user.name="opencode" -c user.email="opencode@local" commit -m "..."`

---

### Task 1: opt-in 异步渲染(TDD)

**Files:**
- Modify: `Sources/CommonMarkUI/MarkdownView.swift`
- Test: `Tests/CommonMarkUITests/MarkdownViewAsyncRenderTests.swift`

- [ ] **Step 1: 写失败测试** — 新建 `Tests/CommonMarkUITests/MarkdownViewAsyncRenderTests.swift`:

```swift
#if canImport(UIKit)
import XCTest
import UIKit
@testable import CommonMarkUI

final class MarkdownViewAsyncRenderTests: XCTestCase {

    /// 泵主 runloop 直至条件满足或超时(异步渲染经 MainActor.run 完成,需泵主线程)。
    private func pumpUntil(_ timeout: TimeInterval = 5, _ condition: () -> Bool) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while !condition() && Date() < deadline {
            RunLoop.current.run(mode: .default, before: Date().addingTimeInterval(0.01))
        }
        return condition()
    }

    func testSyncDefaultUnchanged() {
        let view = MarkdownView(frame: .zero, textContainer: nil)
        view.html = "<p>hello sync</p>"
        // 默认同步:attributedText 立即可用
        XCTAssertTrue(view.attributedText?.string.contains("hello sync") ?? false)
    }

    func testAsyncHtmlRenderEventuallySetsAttributedText() {
        let view = MarkdownView(frame: .zero, textContainer: nil)
        view.rendersAsynchronously = true
        view.html = "<p>hello async</p>"
        XCTAssertTrue(pumpUntil { view.attributedText?.string.contains("hello async") ?? false },
                      "异步渲染应最终产出内容")
    }

    func testAsyncMarkdownRenderEventuallySetsAttributedText() {
        let view = MarkdownView(frame: .zero, textContainer: nil)
        view.rendersAsynchronously = true
        view.markdown = "# 标题\n\n正文 **粗体**"
        XCTAssertTrue(pumpUntil { view.attributedText?.string.contains("正文") ?? false },
                      "异步 markdown 渲染应最终产出内容")
    }

    func testStaleRenderDiscarded() {
        let view = MarkdownView(frame: .zero, textContainer: nil)
        view.rendersAsynchronously = true
        view.html = "<p>first content</p>"
        view.html = "<p>second content</p>"  // 立即覆盖
        XCTAssertTrue(pumpUntil { view.attributedText?.string.contains("second content") ?? false })
        XCTAssertFalse(view.attributedText?.string.contains("first content") ?? false,
                       "陈旧渲染不应被应用")
    }
}
#endif
```

- [ ] **Step 2: 跑测试确认失败**

Run: `xcodebuild test -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -only-testing:CommonMarkUITests/MarkdownViewAsyncRenderTests 2>&1 | grep -E "error:|Executed|failed" | tail -3`
Expected: 编译失败(`rendersAsynchronously` 未定义)。

- [ ] **Step 3: 实现**

`MarkdownView.swift` 改动:

**(a) 属性区(`activeContent` 声明附近)加:**

```swift
    /// 异步渲染开关:为 true 时,html/markdown 解析与 attributed string 构建在后台线程,
    /// 结果回主线程应用,不阻塞主线程。默认 false(同步,设置后 attributedText 立即可用)。
    @objc public var rendersAsynchronously: Bool = false

    /// 代际守卫:异步渲染完成时若已有更新渲染则丢弃。
    private var renderGeneration = 0
```

**(b) `renderHtml()` 重构为同步/异步分发:**

把现有 `renderHtml()` 整体改为:

```swift
    private func renderHtml() {
        embeddedContents = []
        embeddedViewManager.removeAll()
        lastRenderedWidth = 0
        var options = Self.htmlOptions(for: style)
        // 约束图片等附件不超过文本宽度(行为对齐 CMKCoreText demo)
        options[CMKMaxImageSize] = NSValue(
            cgSize: CGSize(width: effectiveContentWidth(), height: 100_000))

        if rendersAsynchronously {
            renderGeneration += 1
            let generation = renderGeneration
            let htmlSnapshot = html
            Task.detached(priority: .userInitiated) { [weak self] in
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

        guard let data = html.data(using: .utf8),
            let builder = HTMLAttributedStringBuilder(html: data, options: options),
            let rendered = builder.generatedAttributedString()
        else {
            attributedText = NSAttributedString(
                string: html,
                attributes: [.font: style.bodyFont, .foregroundColor: style.textColor])
            return
        }
        let final = NSMutableAttributedString(attributedString: rendered)
        HTMLAttachmentLinkInjector.inject(into: final)
        attributedText = final
        HTMLRemoteImageLoader.loadRemoteImages(in: self, loader: imageLoader)
    }
```

**(c) `renderMarkdown()` 重构为同步/异步分发:**

把现有 `renderMarkdown()` 整体改为:

```swift
    private func renderMarkdown() {
        if rendersAsynchronously {
            renderGeneration += 1
            let generation = renderGeneration
            let markdownSnapshot = markdown
            let styleSnapshot = style
            let width = effectiveContentWidth()
            Task.detached(priority: .userInitiated) { [weak self] in
                let document = Self.parser.parse(markdownSnapshot)
                let result = AttributedStringRenderer(style: styleSnapshot, contentWidth: width)
                    .renderResult(document)
                await MainActor.run {
                    guard let self, generation == self.renderGeneration else { return }
                    self.lastRenderedWidth = width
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
        lastRenderedWidth = effectiveContentWidth()
        let result = AttributedStringRenderer(style: style, contentWidth: lastRenderedWidth)
            .renderResult(document)
        attributedText = result.string
        embeddedContents = result.embeddedContents
        embeddedViewManager.install(contents: embeddedContents, in: self) { [weak self] content in
            guard let self else { return UIView() }
            return self.makeEmbeddedView(for: content)
        }
        HTMLRemoteImageLoader.loadRemoteImages(in: self, loader: imageLoader)
    }
```

注意:同步版末尾补一行 `HTMLRemoteImageLoader.loadRemoteImages(in: self, loader: imageLoader)`(#2 已加在 renderHtml,renderMarkdown 之前漏了 — 若已有则勿重复)。

- [ ] **Step 4: 跑测试确认通过**

Run: `xcodebuild test -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -only-testing:CommonMarkUITests/MarkdownViewAsyncRenderTests 2>&1 | grep -E "error:|Executed|failed" | tail -3`
Expected: `Executed 4 tests, with 0 failures`。

- [ ] **Step 5: 提交**

```bash
git add Sources/CommonMarkUI/MarkdownView.swift Tests/CommonMarkUITests/MarkdownViewAsyncRenderTests.swift
git -c user.name="opencode" -c user.email="opencode@local" commit -m "feat(ui): add opt-in asynchronous rendering for large documents"
```

---

### Task 2: 全量回归

- [ ] **Step 1: macOS** — `swift test 2>&1 | grep -cE "error:|failed"` → `0`
- [ ] **Step 2: iOS 库** — `xcodebuild test -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17 Pro' 2>&1 | grep -E "Executed|TEST (SUCCEEDED|FAILED)" | tail -3` → `Executed 103 tests, with 0 failures`(99 + 4 新)。
- [ ] **Step 3: demo** — `xcodebuild test -workspace MarkdownUIDemo/MarkdownUIDemo.xcworkspace -scheme MarkdownUIDemo -destination 'platform=iOS Simulator,name=iPhone 17 Pro' 2>&1 | grep -E "Executed|TEST (SUCCEEDED|FAILED)" | tail -3` → `Executed 18 tests, with 0 failures`。

---

## Self-Review 记录(计划作者已完成)

- **Spec 覆盖**:开关 + 代际守卫 + 双路径异步 + 主线程应用段→Task 1 Step 3;测试四点(同步不变/异步 html/异步 markdown/陈旧丢弃)→Step 1;回归→Task 2。非目标(默认异步/进度指示/增量渲染/builder 微优化/macOS)未纳入。
- **Placeholder 扫描**:所有步骤含完整代码/命令,无 TBD。
- **类型一致性**:`rendersAsynchronously`/`renderGeneration` 在 Task 1 定义与引用一致;`Self.parser`/`AttributedStringRenderer.renderResult`/`HTMLRemoteImageLoader.loadRemoteImages(in:loader:)`/`HTMLAttachmentLinkInjector.inject(into:)` 均既有签名一致;`MainActor.run` 闭包内 `self` 强引用(guard let self)一致。
