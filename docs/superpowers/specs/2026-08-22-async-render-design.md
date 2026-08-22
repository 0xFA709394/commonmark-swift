# HTML/markdown 大文档异步渲染设计

**日期:** 2026-08-22
**状态:** 已确认(用户批准)
**关联:** HTML 渲染优化 #4(渲染性能,大文档)

## 背景与实测

HTML/markdown 渲染当前同步阻塞主线程:`MarkdownView.renderHtml()`/`renderMarkdown()` 同步执行;内化 builder 的 `generatedAttributedString()` 同步包装(`Task.detached` + semaphore,工作虽在后台但主线程等待)。

实测(iPhone 17 Pro 模拟器):**WarAndPeace(3.4MB)渲染 ~1.82s** 主线程阻塞;KB 级典型内容毫秒级。问题真实但仅限超大文档。

**关键约束:** 现有 API 是同步契约(`set html`/`set markdown` → `attributedText` 立即可用),测试与调用方依赖。异步化是行为变化 → 采用 opt-in,默认保持同步。

## 目标

提供 opt-in 异步渲染:开启后,大文档解析/构建在后台线程,结果回主线程应用,不阻塞主线程。默认同步行为不变(测试/既有调用方零影响)。

## 已确认的关键决策

| 决策点 | 结论 |
|---|---|
| 开关 | `MarkdownView.rendersAsynchronously: Bool`(公开,默认 `false` = 现有同步行为)。opt-in,非破坏性。 |
| 异步路径 | 开启时:`renderHtml()`/`renderMarkdown()` 把「解析 + 构建 attributed string」放 `Task.detached`,完成后回主线程应用。 |
| 线程安全 | CommonMark parser 纯 Swift 无 UIKit;`AttributedStringRenderer`/builder 仅创建 UIFont/UIColor/NSAttributedString(iOS 11+ 线程安全创建);附件 image 在布局期(主线程)惰性解析。后台构建安全。 |
| 陈旧渲染守卫 | 代际计数器(`renderGeneration`):异步完成时若代际已过期(期间有新 set)则丢弃,不应用。 |
| 加载中行为 | 异步渲染期间保留当前内容(不清空);渲染完成替换。 |
| 应用段(主线程) | 设 `attributedText`、装嵌入视图(UIKit,仅主线程)、触发远程图加载(#2)。 |
| HTML 路径 | builder 用 async `generatedAttributedString()`(既有),弃 semaphore 同步包装。 |

## 架构

```
set html/markdown
  → rendersAsynchronously?
     false: 现有同步路径(零变化)
     true:
       renderGeneration += 1
       let gen = renderGeneration
       Task.detached(.userInitiated):
         html: HTMLAttributedStringBuilder(...)?.generatedAttributedString() async → NSMutableAttributedString + inject link
         markdown: Parser.parse → AttributedStringRenderer.renderResult (off-main)
         → await MainActor.run:
             guard gen == renderGeneration else { return }  // 陈旧丢弃
             attributedText = ...
             (markdown) embeddedViewManager.install / (html) removeAll
             HTMLRemoteImageLoader.loadRemoteImages(...)
```

## 改动清单

1. `Sources/CommonMarkUI/MarkdownView.swift`:
   - 新增 `@objc public var rendersAsynchronously: Bool = false`。
   - 新增 `private var renderGeneration = 0`。
   - `renderActiveContent()` 分支:异步则走后台路径,否则现有同步。
   - `renderHtml()`:同步版保留;新增异步版(后台 builder async → 主线程应用 + link inject + removeAll + loadRemoteImages)。
   - `renderMarkdown()`:同步版保留;新增异步版(后台 parse+renderResult → 主线程应用 attributedText + install embedded views + loadRemoteImages)。
2. 测试 `Tests/CommonMarkUITests/MarkdownViewAsyncRenderTests.swift`(`@testable import`,XCTest expectation 异步等待):
   - `testAsyncHtmlRenderEventuallySetsAttributedText`:开启异步 + 设大段 HTML → 默认 attributedText 空,`waitForExpectations` 后非空且含文本。
   - `testAsyncMarkdownRenderEventuallySetsAttributedText`:markdown 同理。
   - `testStaleRenderDiscarded`:快速连设两次 html,最终 attributedText 为第二次内容。
   - `testSyncDefaultUnchanged`:不开异步 → 设 html 后 attributedText 立即非空(同步契约)。
   - 回归:既有库 + demo 测试全绿。

## 测试

TDD,iOS 模拟器(XCTest expectation 异步):
- 异步路径最终产出正确内容。
- 陈旧渲染被丢弃。
- 默认同步契约不变。

## 风险与对策

1. **同步契约破坏**:opt-in 默认 false,默认路径零变化;测试走同步路径不受影响。
2. **线程安全**:后台仅创建值类型属性串/字体/颜色;UIKit 视图操作全在主线程应用段。
3. **陈旧覆盖**:代际守卫;快速连设只应用最后一次。
4. **builder 缓存**:`cachedResult` 既有;异步复用。
5. **UIScreen.main**:`AttachmentPlaceholder` 仅在布局期(主线程)调用,异步构建期不触发 — 安全。

## 非目标

- 默认异步(保持同步契约)
- 渲染进度指示、增量渲染、markdown 原生大文档优化(同机制自然受益,不单独测)
- builder 内部算法优化(字体匹配/CSS 解析微优化)
- macOS
