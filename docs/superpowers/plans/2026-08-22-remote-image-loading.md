# HTML 远程图片异步加载实现计划

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 按 `docs/superpowers/specs/2026-08-22-remote-image-loading-design.md` 让 HTML `<img src="https://...">` 远程图片异步加载:占位 → 加载 → 换真图局部重排;失败保留占位。

**Architecture:** 新增 `HTMLRemoteImageLoader`(内部 helper):枚举 textStorage 中远程 `ImageTextAttachment` → 经 `MarkdownImageLoader` 异步加载 → 设 `attachment.image`(触发 `_updateSizes`)→ 局部重排。在 `MarkdownView.renderHtml()`/`renderMarkdown()` 设置 attributedText 后统一调用,覆盖整文档 HTML 与 markdown 内嵌 HTML。

**Tech Stack:** Swift 5.9、UIKit、XCTest(iOS 模拟器 `iPhone 17 Pro`)。

## 仓库关键事实(执行时不要重新探索)

- `ImageTextAttachment`(`Sources/CommonMarkUI/html/ImageTextAttachment.swift`):`contentURL: URL?`、`image: UIImage?` setter 触发 `_updateSizes(from:)`;远程图当前经 #1 占位分支返回占位图(不写 `_image`)。
- `MarkdownImageLoader` 协议(`Sources/CommonMarkUI/ImageLoader.swift`):`func loadImage(for url: URL, completion: @escaping (UIImage?) -> Void)`,主线程回调。
- `EmbeddedViewManager.syncAttachmentSizes`(`EmbeddedViewManager.swift:85-90`)局部重排模式:`textStorage.edited(.editedAttributes, range:, changeInLength:0)` + `layoutManager.invalidateGlyphs(forCharacterRange:...)` + `layoutManager.invalidateLayout(forCharacterRange:...)`。
- `MarkdownView`:`renderMarkdown()`(`MarkdownView.swift:147-158`,`embeddedViewManager.install(...)` 在 154-157)、`renderHtml()`(`181` 行 `attributedText = final`)、`imageLoader` 属性(89 行)。
- 测试 target `CommonMarkUITests` 用 `@testable import CommonMarkUI`。
- 测试命令:`xcodebuild test -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -only-testing:CommonMarkUITests/<Class> 2>&1 | grep -E "error:|Executed|failed" | tail -3`
- 提交:`git -c user.name="opencode" -c user.email="opencode@local" commit -m "..."`

---

### Task 1: HTMLRemoteImageLoader + 接入(TDD)

**Files:**
- Create: `Sources/CommonMarkUI/html/HTMLRemoteImageLoader.swift`
- Modify: `Sources/CommonMarkUI/MarkdownView.swift`(`renderMarkdown`、`renderHtml`)
- Test: `Tests/CommonMarkUITests/HTMLRemoteImageLoaderTests.swift`

- [ ] **Step 1: 写失败测试** — 新建 `Tests/CommonMarkUITests/HTMLRemoteImageLoaderTests.swift`:

```swift
#if canImport(UIKit)
import XCTest
import UIKit
@testable import CommonMarkUI

/// 桩加载器:立即在主线程返回固定测试图(或 nil 表示失败)。
private final class StubImageLoader: MarkdownImageLoader {
    let image: UIImage?
    private(set) var callCount = 0
    init(image: UIImage?) { self.image = image }
    func loadImage(for url: URL, completion: @escaping (UIImage?) -> Void) {
        callCount += 1
        completion(image)
    }
}

final class HTMLRemoteImageLoaderTests: XCTestCase {

    /// 2×2 实色测试图(与占位图的 SF Symbol 区分)。
    private func makeTestImage() -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 2, height: 2))
        return renderer.image { ctx in UIColor.red.setFill(); ctx.fill(CGRect(x: 0, y: 0, width: 2, height: 2)) }
    }

    private func viewWithHTML(_ html: String, loader: any MarkdownImageLoader) -> MarkdownView {
        let view = MarkdownView(frame: CGRect(x: 0, y: 0, width: 390, height: 800), textContainer: nil)
        view.imageLoader = loader
        view.html = html
        return view
    }

    private func firstAttachment(in view: MarkdownView) -> NSTextAttachment? {
        guard let text = view.attributedText else { return nil }
        var found: NSTextAttachment?
        text.enumerateAttribute(.attachment, in: NSRange(location: 0, length: text.length)) { value, _, stop in
            if let att = value as? NSTextAttachment { found = att; stop.pointee = true }
        }
        return found
    }

    func testRemoteImageLoadsAndSwapsPlaceholder() {
        let stub = StubImageLoader(image: makeTestImage())
        let view = viewWithHTML(#"<img width="80" height="60" src="https://example.com/remote.png">"#, loader: stub)
        // 渲染后(同步路径)远程图应已被 stub 立即替换
        let att = firstAttachment(in: view) as? ImageTextAttachment
        XCTAssertNotNil(att)
        XCTAssertEqual(stub.callCount, 1, "loader 应被调用一次")
        // 真图尺寸 2×2;占位图尺寸为 displaySize(80×60) → 用尺寸区分是否已换成真图
        XCTAssertEqual(att?.image?.size, CGSize(width: 2, height: 2), "应为加载后的真图,非占位")
    }

    func testLocalFileImageNotReloaded() {
        let stub = StubImageLoader(image: makeTestImage())
        let view = viewWithHTML(#"<img width="80" height="60" src="local.png">"#, loader: stub)
        XCTAssertEqual(stub.callCount, 0, "本地图不应触发 loader")
    }

    func testFailedLoadKeepsPlaceholder() {
        let stub = StubImageLoader(image: nil)
        let view = viewWithHTML(#"<img width="80" height="60" src="https://example.com/remote.png">"#, loader: stub)
        let att = firstAttachment(in: view) as? ImageTextAttachment
        XCTAssertNotNil(att)
        XCTAssertEqual(stub.callCount, 1)
        // 失败:保留占位图(非 nil),尺寸仍为 displaySize 80×60
        XCTAssertNotNil(att?.image, "失败后仍应有占位图")
        XCTAssertEqual(att?.displaySize, CGSize(width: 80, height: 60))
    }

    func testMarkdownEmbeddedHtmlImageLoads() {
        let stub = StubImageLoader(image: makeTestImage())
        let view = MarkdownView(frame: CGRect(x: 0, y: 0, width: 390, height: 800), textContainer: nil)
        view.imageLoader = stub
        view.markdown = "前文\n\n<div><img width=\"80\" height=\"60\" src=\"https://example.com/e.png\"></div>"
        let att = firstAttachment(in: view) as? ImageTextAttachment
        XCTAssertEqual(stub.callCount, 1, "markdown 内嵌 HTML 的远程图也应加载")
        XCTAssertNotNil(att?.image)
    }
}
#endif
```

- [ ] **Step 2: 跑测试确认失败**

Run: `xcodebuild test -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -only-testing:CommonMarkUITests/HTMLRemoteImageLoaderTests 2>&1 | grep -E "error:|Executed|failed" | tail -4`
Expected: 失败(远程图未加载 — image 为占位尺寸 80×60 而非 2×2;loader 未调用)。

- [ ] **Step 3: 实现 helper** — 新建 `Sources/CommonMarkUI/html/HTMLRemoteImageLoader.swift`:

```swift
#if canImport(UIKit)
import UIKit

/// HTML 远程图片异步加载协调器(内部)。
/// 枚举 textStorage 中的远程 ImageTextAttachment,经 MarkdownImageLoader 加载后就地更新并局部重排。
enum HTMLRemoteImageLoader {

    static func loadRemoteImages(in textView: UITextView, loader: any MarkdownImageLoader) {
        let storage = textView.textStorage
        var targets: [(attachment: ImageTextAttachment, url: URL, range: NSRange)] = []
        storage.enumerateAttribute(
            .attachment, in: NSRange(location: 0, length: storage.length)
        ) { value, range, _ in
            if let att = value as? ImageTextAttachment,
                let url = att.contentURL, !url.isFileURL
            {
                targets.append((att, url, range))
            }
        }

        for (attachment, url, range) in targets {
            loader.loadImage(for: url) { [weak textView, weak attachment] image in
                guard let textView, let attachment else { return }
                guard let image else { return }  // 失败保留占位图
                attachment.image = image  // 触发 _updateSizes 更新 displaySize
                // 校验 range 仍有效(re-render 可能已改变文本)
                guard range.upperBound <= textView.textStorage.length else { return }
                textView.textStorage.edited(.editedAttributes, range: range, changeInLength: 0)
                textView.layoutManager.invalidateGlyphs(
                    forCharacterRange: range, changeInLength: 0, actualCharacterRange: nil)
                textView.layoutManager.invalidateLayout(
                    forCharacterRange: range, actualCharacterRange: nil)
            }
        }
    }
}
#endif
```

- [ ] **Step 4: 接入 MarkdownView**

`MarkdownView.swift` 的 `renderMarkdown()` 末尾(`embeddedViewManager.install(...)` 之后)追加:

```swift
        HTMLRemoteImageLoader.loadRemoteImages(in: self, loader: imageLoader)
```

`renderHtml()` 中 `attributedText = final` 之后追加同一调用:

```swift
        let final = NSMutableAttributedString(attributedString: rendered)
        HTMLAttachmentLinkInjector.inject(into: final)
        attributedText = final
        HTMLRemoteImageLoader.loadRemoteImages(in: self, loader: imageLoader)
    }
```

- [ ] **Step 5: 跑测试确认通过**

Run: `xcodebuild test -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -only-testing:CommonMarkUITests/HTMLRemoteImageLoaderTests 2>&1 | grep -E "error:|Executed|failed" | tail -3`
Expected: `Executed 4 tests, with 0 failures`。

- [ ] **Step 6: 提交**

```bash
git add Sources/CommonMarkUI/html/HTMLRemoteImageLoader.swift Sources/CommonMarkUI/MarkdownView.swift Tests/CommonMarkUITests/HTMLRemoteImageLoaderTests.swift
git -c user.name="opencode" -c user.email="opencode@local" commit -m "feat(ui): async-load remote HTML images with placeholder-to-image swap"
```

---

### Task 2: 全量回归

- [ ] **Step 1: macOS**

Run: `swift test 2>&1 | grep -cE "error:|failed"` → Expected: `0`

- [ ] **Step 2: iOS 库**

Run: `xcodebuild test -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17 Pro' 2>&1 | grep -E "Executed|TEST (SUCCEEDED|FAILED)" | tail -3`
Expected: `Executed 96 tests, with 0 failures`(92 + 4 新),`TEST SUCCEEDED`。

- [ ] **Step 3: demo**

Run: `xcodebuild test -workspace MarkdownUIDemo/MarkdownUIDemo.xcworkspace -scheme MarkdownUIDemo -destination 'platform=iOS Simulator,name=iPhone 17 Pro' 2>&1 | grep -E "Executed|TEST (SUCCEEDED|FAILED)" | tail -3`
Expected: `Executed 18 tests, with 0 failures`,`TEST SUCCEEDED`。

- [ ] **Step 4: 视觉核对(可选)**

demo "CMKCoreText HTML 示例" → Image.html:远程 `Cocoanetics_Square.jpg` 应由占位变为真图(需网络)。

---

## Self-Review 记录(计划作者已完成)

- **Spec 覆盖**:helper 新建→Task 1 Step 3;接入两处→Step 4;测试四点(换图/本地不加载/失败保留占位/markdown 内嵌)→Step 1;回归→Task 2。非目标(磁盘缓存/进度/重试 UI/markdown 覆盖视图)均未纳入。
- **Placeholder 扫描**:所有步骤含完整代码/命令,无 TBD。
- **类型一致性**:`HTMLRemoteImageLoader.loadRemoteImages(in:loader:)` 签名一致;`MarkdownImageLoader.loadImage(for:completion:)` 与既有协议一致;`ImageTextAttachment.image`/`displaySize`/`contentURL` 既有成员一致。
